import Foundation
import Combine

/// 单个难度档位胜率统计
public struct DifficultyStats: Equatable, Sendable {
    public let difficulty: AIDifficulty
    public let wins: Int
    public let losses: Int
    public let draws: Int

    public var total: Int { wins + losses + draws }

    public var winRate: Double {
        guard total > 0 else { return 0 }
        return Double(wins) / Double(total)
    }

    public var winRatePercentageText: String {
        guard total > 0 else { return "--" }
        return "\(Int((winRate * 100).rounded()))%"
    }
}

/// 积分曲线数据点
public struct EloTrendPoint: Identifiable, Equatable, Sendable {
    public let id: Int
    public let index: Int
    public let elo: Int
    public let date: Date
}

/// 本地持久化存档结构
public struct PersistedPlayerProfile: Codable, Equatable, Sendable {
    public var currentElo: Int
    public var history: [MatchRecord]
    public var soundEnabled: Bool
    public var hapticsEnabled: Bool

    public static let initialElo = 1200

    public init(
        currentElo: Int = PersistedPlayerProfile.initialElo,
        history: [MatchRecord] = [],
        soundEnabled: Bool = true,
        hapticsEnabled: Bool = true
    ) {
        self.currentElo = currentElo
        self.history = history
        self.soundEnabled = soundEnabled
        self.hapticsEnabled = hapticsEnabled
    }
}

/// 本地 Elo 水平评估、玩家昵称与历史对局存储（UserDefaults JSON 持久化）
@MainActor
public final class RatingStore: ObservableObject {
    public nonisolated static let defaultStorageKey = "com.leongyutrading.lychinesechess.playerProfile.v1"
    public nonisolated static let nicknameStorageKey = "com.leongyutrading.lychinesechess.playerNickname.v1"

    @Published public private(set) var profile: PersistedPlayerProfile
    @Published public private(set) var playerNickname: String

    private let defaults: UserDefaults
    private let storageKey: String
    private let nicknameKey: String

    public init(
        defaults: UserDefaults = .standard,
        storageKey: String = RatingStore.defaultStorageKey,
        nicknameKey: String = RatingStore.nicknameStorageKey
    ) {
        self.defaults = defaults
        self.storageKey = storageKey
        self.nicknameKey = nicknameKey
        if let data = defaults.data(forKey: storageKey),
           let decoded = try? JSONDecoder().decode(PersistedPlayerProfile.self, from: data) {
            self.profile = decoded
        } else {
            self.profile = PersistedPlayerProfile()
        }
        let savedName = defaults.string(forKey: nicknameKey)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        self.playerNickname = String(savedName.prefix(8))
    }

    public var hasConfiguredNickname: Bool {
        !playerNickname.isEmpty
    }

    public var displayNickname: String {
        playerNickname.isEmpty ? "棋友" : playerNickname
    }

    /// 首次启动永久保存 1~8 位玩家昵称
    @discardableResult
    public func saveInitialNickname(_ rawName: String) -> Bool {
        let trimmed = rawName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, trimmed.count <= 8 else { return false }
        playerNickname = trimmed
        defaults.set(trimmed, forKey: nicknameKey)
        return true
    }

    // MARK: - 实时指标

    public var currentElo: Int { profile.currentElo }

    public var rankTier: RankTier { RankTier.tier(for: currentElo) }

    public var history: [MatchRecord] { profile.history }

    public var totalGames: Int { profile.history.count }

    public var totalWins: Int {
        profile.history.filter { $0.result == .win }.count
    }

    public var totalLosses: Int {
        profile.history.filter { $0.result == .loss }.count
    }

    public var totalDraws: Int {
        profile.history.filter { $0.result == .draw }.count
    }

    public var overallWinRate: Double {
        guard totalGames > 0 else { return 0 }
        return Double(totalWins) / Double(totalGames)
    }

    public var overallWinRateText: String {
        guard totalGames > 0 else { return "0.0%" }
        return String(format: "%.1f%%", overallWinRate * 100.0)
    }

    public var soundEnabled: Bool {
        get { profile.soundEnabled }
        set {
            profile.soundEnabled = newValue
            persist()
        }
    }

    public var hapticsEnabled: Bool {
        get { profile.hapticsEnabled }
        set {
            profile.hapticsEnabled = newValue
            persist()
        }
    }

    public func stats(for difficulty: AIDifficulty) -> DifficultyStats {
        let filtered = profile.history.filter { $0.difficulty == difficulty }
        let w = filtered.filter { $0.result == .win }.count
        let l = filtered.filter { $0.result == .loss }.count
        let d = filtered.filter { $0.result == .draw }.count
        return DifficultyStats(difficulty: difficulty, wins: w, losses: l, draws: d)
    }

    /// 获取近 15 局的 Elo 曲线点（按时间从旧到新排列）
    public func recentEloTrend(limit: Int = 15) -> [EloTrendPoint] {
        let chronological = Array(profile.history.reversed())
        if chronological.isEmpty {
            return [EloTrendPoint(id: 0, index: 1, elo: currentElo, date: Date())]
        }
        let slice = Array(chronological.suffix(limit))
        var points: [EloTrendPoint] = []
        points.reserveCapacity(slice.count + 1)

        // 加入切片起点前的基准分，让单局也能画出走势线段
        if let first = slice.first, slice.count < limit {
            points.append(EloTrendPoint(id: 0, index: 1, elo: first.eloBefore, date: first.date))
            for (idx, rec) in slice.enumerated() {
                points.append(EloTrendPoint(id: idx + 1, index: idx + 2, elo: rec.eloAfter, date: rec.date))
            }
        } else {
            for (idx, rec) in slice.enumerated() {
                points.append(EloTrendPoint(id: idx, index: idx + 1, elo: rec.eloAfter, date: rec.date))
            }
        }
        return points
    }

    // MARK: - 计算与记录对局结果

    /// 按需求规格计算单局 Elo 增减
    public static func eloDelta(for difficulty: AIDifficulty, result: PlayerMatchResult) -> Int {
        switch result {
        case .win:  return difficulty.winEloDelta
        case .loss: return difficulty.lossEloDelta
        case .draw: return 0
        }
    }

    /// 记录一场已结束的人机对局并立即持久化
    @discardableResult
    public func recordMatch(
        difficulty: AIDifficulty,
        playerSide: PieceColor,
        result: PlayerMatchResult,
        endReason: GameEndReason,
        totalRounds: Int,
        durationSeconds: Int
    ) -> MatchRecord {
        let before = profile.currentElo
        let delta = Self.eloDelta(for: difficulty, result: result)
        let after = max(100, before + delta)

        let record = MatchRecord(
            difficulty: difficulty,
            playerSide: playerSide,
            result: result,
            endReason: endReason,
            eloBefore: before,
            eloAfter: after,
            eloDelta: after - before,
            totalRounds: max(1, totalRounds),
            durationSeconds: max(1, durationSeconds)
        )

        profile.currentElo = after
        profile.history.insert(record, at: 0)
        // 保留最近 200 条历史记录以控制存储体积
        if profile.history.count > 200 {
            profile.history = Array(profile.history.prefix(200))
        }
        persist()
        return record
    }

    /// 生成战绩分享文案
    public var shareSummaryText: String {
        "我在《中国象棋》中已达到「\(rankTier.title)」段位（Elo \(currentElo)），总计对弈 \(totalGames) 场，总胜率 \(overallWinRateText)！"
    }

    public func resetAll() {
        profile = PersistedPlayerProfile()
        persist()
    }

    private func persist() {
        if let data = try? JSONEncoder().encode(profile) {
            defaults.set(data, forKey: storageKey)
        }
    }
}
