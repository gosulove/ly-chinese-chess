import Foundation

/// 人机难度档位
public enum AIDifficulty: String, Codable, CaseIterable, Identifiable, Sendable {
    case easy
    case medium
    case hard
    case master

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .easy:   return "初级"
        case .medium: return "中级"
        case .hard:   return "高级"
        case .master: return "大师"
        }
    }

    public var subtitle: String {
        switch self {
        case .easy:   return "入门新手"
        case .medium: return "业余进阶"
        case .hard:   return "挑战高手"
        case .master: return "棋坛宗师"
        }
    }

    public var cardDescription: String {
        switch self {
        case .easy:   return "适合刚懂规则、练习基本杀法的棋友"
        case .medium: return "计算深 3~4 步，攻守兼备，最适合切磋"
        case .hard:   return "计算深 6~8 层，经典开局，战术敏锐"
        case .master: return "迭代加深 8~10 层，特级大师中残局与开局库"
        }
    }

    public var aiDisplayName: String {
        "AI 弈客 · \(title)"
    }

    public var winEloDelta: Int {
        switch self {
        case .easy:   return 10
        case .medium: return 25
        case .hard:   return 45
        case .master: return 65
        }
    }

    public var lossEloDelta: Int {
        switch self {
        case .easy:   return -25
        case .medium: return -15
        case .hard:   return -5
        case .master: return -2
        }
    }

    /// 推荐难度（依据当前 Elo 自动提示）
    public static func recommended(for elo: Int) -> AIDifficulty {
        if elo < 1200 {
            return .easy
        } else if elo < 1500 {
            return .medium
        } else if elo < 1750 {
            return .hard
        } else {
            return .master
        }
    }
}

/// 对局胜负结果（以玩家视角）
public enum PlayerMatchResult: String, Codable, Sendable {
    case win
    case loss
    case draw

    public var shortLabel: String {
        switch self {
        case .win:  return "胜"
        case .loss: return "负"
        case .draw: return "和"
        }
    }
}

/// 对局终局原因
public enum GameEndReason: String, Codable, Sendable {
    case checkmate                // 绝杀
    case stalemate                // 困毙（象棋中无合法走子判负）
    case perpetualCheckLoss       // 长将违规判负
    case timeout                  // 超时判负
    case repetitionDraw           // 三次重复局面判和
    case sixtyMoveDraw            // 六十回合无吃子判和
    case insufficientMaterialDraw // 双方无攻杀子力判和
    case resignation              // 认输
    case agreedDraw               // 协议求和
    case opponentLeft             // 对手离开房间（好友切磋）

    public var title: String {
        switch self {
        case .checkmate:                return "绝杀"
        case .stalemate:                return "困毙"
        case .perpetualCheckLoss:       return "长将违规 · 判负"
        case .timeout:                  return "超时判负"
        case .repetitionDraw:           return "重复局面和棋"
        case .sixtyMoveDraw:            return "自然限着 · 和棋"
        case .insufficientMaterialDraw: return "死局无攻子 · 和棋"
        case .resignation:              return "认输"
        case .agreedDraw:               return "协议求和"
        case .opponentLeft:             return "对手已离席"
        }
    }
}

/// 好友切磋自定义局时与步时配置（0 表示不限时）
public struct OnlineTimeControl: Equatable, Hashable, Codable, Sendable {
    public var totalTimeSeconds: Int
    public var moveTimeSeconds: Int

    public static let totalPresets: [Int] = [0, 300, 600, 900, 1200]
    public static let movePresets: [Int] = [0, 30, 60, 90, 120]
    public static let `default` = OnlineTimeControl(totalTimeSeconds: 600, moveTimeSeconds: 60)

    public init(totalTimeSeconds: Int = 600, moveTimeSeconds: Int = 60) {
        self.totalTimeSeconds = max(0, totalTimeSeconds)
        self.moveTimeSeconds = max(0, moveTimeSeconds)
    }

    public var hasTimeLimit: Bool {
        totalTimeSeconds > 0 || moveTimeSeconds > 0
    }

    public static func totalLabel(for seconds: Int) -> String {
        seconds <= 0 ? "不限时" : "\(seconds / 60)分"
    }

    public static func moveLabel(for seconds: Int) -> String {
        seconds <= 0 ? "不限时" : "\(seconds)秒"
    }

    public var summaryText: String {
        if totalTimeSeconds <= 0 && moveTimeSeconds <= 0 {
            return "不限时对局"
        }
        let totalStr = totalTimeSeconds <= 0 ? "不限局时" : "\(totalTimeSeconds / 60)分钟"
        let moveStr = moveTimeSeconds <= 0 ? "不限步时" : "步时\(moveTimeSeconds)秒"
        return "\(totalStr) · \(moveStr)"
    }
}

/// 吃子强化动效事件（供人机与好友切磋棋盘触发 0.52s 放大拍下 + 双层冲击波 + 棋盘微震 + 被吃子退场 + 「吃」字悬停）
public struct CaptureEffectEvent: Identifiable, Equatable, Sendable {
    public let id: UUID
    public let fromPosition: BoardPosition
    public let position: BoardPosition
    public let attackerPiece: Piece
    public let capturedPiece: Piece

    public init(
        id: UUID = UUID(),
        fromPosition: BoardPosition,
        position: BoardPosition,
        attackerPiece: Piece,
        capturedPiece: Piece
    ) {
        self.id = id
        self.fromPosition = fromPosition
        self.position = position
        self.attackerPiece = attackerPiece
        self.capturedPiece = capturedPiece
    }
}

/// 对局状态
public enum GameStatus: Equatable, Sendable {
    case playing
    case check(PieceColor) // 指定阵营正被将军
    case finished(winner: PieceColor?, reason: GameEndReason)

    public var isFinished: Bool {
        if case .finished = self { return true }
        return false
    }
}

/// 历史对局记录
public struct MatchRecord: Identifiable, Codable, Equatable, Sendable {
    public let id: UUID
    public let date: Date
    public let difficulty: AIDifficulty
    public let playerSide: PieceColor
    public let result: PlayerMatchResult
    public let endReason: GameEndReason
    public let eloBefore: Int
    public let eloAfter: Int
    public let eloDelta: Int
    public let totalRounds: Int
    public let durationSeconds: Int

    public init(
        id: UUID = UUID(),
        date: Date = Date(),
        difficulty: AIDifficulty,
        playerSide: PieceColor,
        result: PlayerMatchResult,
        endReason: GameEndReason,
        eloBefore: Int,
        eloAfter: Int,
        eloDelta: Int,
        totalRounds: Int,
        durationSeconds: Int
    ) {
        self.id = id
        self.date = date
        self.difficulty = difficulty
        self.playerSide = playerSide
        self.result = result
        self.endReason = endReason
        self.eloBefore = eloBefore
        self.eloAfter = eloAfter
        self.eloDelta = eloDelta
        self.totalRounds = totalRounds
        self.durationSeconds = durationSeconds
    }
}

/// 段位信息
public struct RankTier: Equatable, Sendable {
    public let title: String
    public let minElo: Int
    public let nextTierTitle: String?
    public let nextTierElo: Int?

    public static func tier(for elo: Int) -> RankTier {
        if elo < 1150 {
            return RankTier(title: "新手入门", minElo: 800, nextTierTitle: "业余初级", nextTierElo: 1150)
        } else if elo < 1350 {
            return RankTier(title: "业余初级", minElo: 1150, nextTierTitle: "业余中级", nextTierElo: 1350)
        } else if elo < 1550 {
            return RankTier(title: "业余中级", minElo: 1350, nextTierTitle: "业余高手", nextTierElo: 1550)
        } else if elo < 1750 {
            return RankTier(title: "业余高手", minElo: 1550, nextTierTitle: "棋坛名家", nextTierElo: 1750)
        } else {
            return RankTier(title: "棋坛名家", minElo: 1750, nextTierTitle: nil, nextTierElo: nil)
        }
    }

    public func progress(for elo: Int) -> Double {
        guard let nextElo = nextTierElo else { return 1.0 }
        let span = max(1, nextElo - minElo)
        let clamped = min(max(elo - minElo, 0), span)
        return Double(clamped) / Double(span)
    }

    /// 估算击败玩家百分比（仅用于本地友好展示）
    public static func estimatedPercentile(for elo: Int) -> Double {
        let normalized = Double(elo - 1200) / 220.0
        let logistic = 1.0 / (1.0 + exp(-normalized))
        return min(max(logistic * 100.0, 5.0), 99.5)
    }
}
