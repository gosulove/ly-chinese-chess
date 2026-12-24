import Foundation

/// 中国象棋主流开局库（中炮、屏风马、反宫马、顺炮、列炮、仙人指路、飞相局、起马局、过宫炮）
/// 通过 UCCI 招法序列动态构建，并自动左右镜像扩充，确保每一着均经过规则引擎校验。
public final class OpeningBook: Sendable {
    public static let shared = OpeningBook()

    private struct WeightedMove: Sendable {
        let ucci: String
        let weight: Int
    }

    private let entries: [String: [WeightedMove]]

    private init() {
        // 每条开局谱：(UCCI 走法序列, 权重)
        let lines: [([String], Int)] = [
            // 1. 中炮过河车 / 进七兵对屏风马（经典主流）
            (["h2e2", "h9g7", "h0g2", "i9h9", "i0h0", "b9c7", "c3c4", "c6c5", "b0c2"], 10),
            (["h2e2", "h9g7", "h0g2", "c6c5", "i0h0", "b9c7", "c3c4", "h7i7", "b0c2"], 9),
            (["h2e2", "h9g7", "h0g2", "i9h9", "i0h0", "h7i7", "g3g4", "g6g5", "b0c2"], 8),
            (["h2e2", "h9g7", "h0g2", "i9h9", "i0h0", "b9c7", "h0h6", "g6g5", "c3c4"], 7),

            // 2. 中炮对反宫马
            (["h2e2", "b9c7", "h0g2", "h7f7", "i0h0", "h9g7", "c3c4", "i9h9", "b0c2"], 8),
            (["h2e2", "b9c7", "h0g2", "h7f7", "i0h0", "h9g7", "g3g4", "c6c5"], 6),

            // 3. 顺手炮（直车对横车 / 直车对直车）
            (["h2e2", "h7e7", "h0g2", "h9g7", "i0h0", "i9i8", "b0c2", "i8d8"], 7),
            (["h2e2", "h7e7", "h0g2", "h9g7", "i0h0", "i9h9", "h0h6", "b9c7"], 6),

            // 4. 列手炮
            (["h2e2", "b7e7", "h0g2", "b9c7", "i0h0", "a9b9", "b0c2", "h9g7"], 5),

            // 5. 仙人指路对卒底炮 / 对挺卒
            (["c3c4", "b7c7", "h2e2", "b9c7", "h0g2", "c9e7", "i0h0", "h9g7"], 9),
            (["c3c4", "c6c5", "b2e2", "h9g7", "b0c2", "i9h9", "a0b0", "b9c7"], 8),
            (["c3c4", "h9g7", "b2e2", "b9c7", "b0c2", "i9h9", "h0g2", "c6c5"], 7),

            // 6. 飞相局
            (["g0e2", "h7d7", "h0g2", "h9g7", "i0h0", "i9h9", "c3c4", "c6c5"], 7),
            (["g0e2", "b7e7", "h0g2", "b9c7", "b0c2", "a9b9", "i0h0", "h9g7"], 6),

            // 7. 起马局
            (["h0g2", "c6c5", "h2e2", "h9g7", "i0h0", "i9h9", "b0c2", "b9c7"], 6),

            // 8. 过宫炮
            (["h2d2", "h9g7", "h0g2", "i9h9", "i0h0", "c6c5", "c3c4", "b9c7"], 6)
        ]

        var map: [String: [String: Int]] = [:]

        func insertLine(_ line: [String], weight: Int) {
            var board = XiangqiBoard()
            for ucci in line {
                guard let parsed = ChessMove.from(ucci: ucci),
                      let legal = XiangqiRules.validateMove(from: parsed.from, to: parsed.to, in: board) else {
                    break
                }
                let key = board.positionKey
                map[key, default: [:]][legal.ucciNotation, default: 0] += weight
                board.makeMove(legal)
            }
        }

        func mirrorUCCI(_ ucci: String) -> String {
            guard let move = ChessMove.from(ucci: ucci) else { return ucci }
            let mirroredFrom = BoardPosition(file: 8 - move.from.file, rank: move.from.rank)
            let mirroredTo = BoardPosition(file: 8 - move.to.file, rank: move.to.rank)
            return ChessMove(from: mirroredFrom, to: mirroredTo).ucciNotation
        }

        for (line, weight) in lines {
            insertLine(line, weight: weight)
            let mirrored = line.map(mirrorUCCI)
            insertLine(mirrored, weight: weight)
        }

        var compiled: [String: [WeightedMove]] = [:]
        compiled.reserveCapacity(map.count)
        for (posKey, moveWeights) in map {
            compiled[posKey] = moveWeights
                .map { WeightedMove(ucci: $0.key, weight: $0.value) }
                .sorted { $0.weight > $1.weight }
        }
        self.entries = compiled
    }

    /// 查询开局库推荐着法
    /// - Parameters:
    ///   - board: 当前棋盘状态
    ///   - maxPly: 允许查询的最大半回合数（中级 4，高级 8）
    ///   - preferTop: true 时严格偏向高权重主流变化，false 时按权重随机挑选增加趣味性
    public func lookup(for board: XiangqiBoard, maxPly: Int, preferTop: Bool = false) -> ChessMove? {
        guard board.plyCount < maxPly else { return nil }
        guard let candidates = entries[board.positionKey], !candidates.isEmpty else {
            return nil
        }

        let validCandidates: [(ChessMove, Int)] = candidates.compactMap { item in
            guard let parsed = ChessMove.from(ucci: item.ucci),
                  let legal = XiangqiRules.validateMove(from: parsed.from, to: parsed.to, in: board) else {
                return nil
            }
            return (legal, item.weight)
        }
        guard !validCandidates.isEmpty else { return nil }

        if preferTop {
            // 在最高权重主流着法间少量随机，避免每盘完全雷同同时保证零失误
            let topWeight = validCandidates[0].1
            let topTier = validCandidates.filter { $0.1 >= max(1, topWeight - 2) }
            return topTier.randomElement()?.0
        }

        let totalWeight = validCandidates.reduce(0) { $0 + $1.1 }
        var roll = Int.random(in: 0..<max(1, totalWeight))
        for (move, weight) in validCandidates {
            roll -= weight
            if roll < 0 {
                return move
            }
        }
        return validCandidates[0].0
    }
}
