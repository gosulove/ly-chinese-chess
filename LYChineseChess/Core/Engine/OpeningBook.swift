import Foundation

/// 中国象棋主流开局库（29 套经典定式 × 自动左右镜像 = 58 套开局变例，覆盖前 6～7 回合）
/// 涵盖中炮对屏风马、五七/五八炮、中炮对反宫马、顺手炮、列手炮、仙人指路、飞相局、起马局、过宫炮、仕角炮。
public final class OpeningBook: Sendable {
    public static let shared = OpeningBook()

    private struct WeightedMove: Sendable {
        let ucci: String
        let weight: Int
    }

    private let entries: [String: [WeightedMove]]
    public let variationCount: Int

    private init() {
        // 每条开局谱：(UCCI 走法序列, 权重)
        let lines: [([String], Int)] = [
            // === 1. 中炮对屏风马（8 套经典变例）===
            // 1.1 中炮进七兵过河车对屏风马平炮兑车
            (["h2e2", "h9g7", "h0g2", "i9h9", "i0h0", "b9c7", "c3c4", "c6c5", "h0h6", "h7i7", "b0c2", "a9b9"], 10),
            // 1.2 中炮进七兵对屏风马进7卒双炮过河
            (["h2e2", "h9g7", "h0g2", "c6c5", "i0h0", "b9c7", "c3c4", "h7i7", "b0c2", "i9h9", "a0b0", "c9e7"], 10),
            // 1.3 中炮进三兵对屏风马进3卒
            (["h2e2", "h9g7", "h0g2", "i9h9", "i0h0", "b9c7", "g3g4", "g6g5", "b0c2", "h7i7", "a0b0", "a9b9"], 9),
            // 1.4 中炮过河车急进中兵对屏风马
            (["h2e2", "h9g7", "h0g2", "i9h9", "i0h0", "b9c7", "h0h6", "g6g5", "e3e4", "c9e7", "b0c2", "d9e8"], 8),
            // 1.5 五七炮进三兵对屏风马
            (["h2e2", "h9g7", "h0g2", "c6c5", "i0h0", "b9c7", "g3g4", "i9h9", "b2c2", "h7i7", "b0a2", "c9e7"], 9),
            // 1.6 五八炮进七兵对屏风马
            (["h2e2", "h9g7", "h0g2", "i9h9", "i0h0", "b9c7", "b0c2", "c6c5", "b2b4", "h7i7", "c3c4", "c9e7"], 8),
            // 1.7 五六炮对屏风马
            (["h2e2", "h9g7", "h0g2", "i9h9", "i0h0", "b9c7", "c3c4", "c6c5", "b0c2", "c9e7", "b2d2", "d9e8"], 9),
            // 1.8 中炮巡河炮对屏风马补士象
            (["h2e2", "h9g7", "h0g2", "i9h9", "i0h0", "b9c7", "b0c2", "c6c5", "b2b4", "d9e8", "c3c4", "c9e7"], 7),

            // === 2. 中炮对反宫马（4 套变例）===
            // 2.1 中炮进七兵对反宫马
            (["h2e2", "b9c7", "h0g2", "h7f7", "i0h0", "h9g7", "c3c4", "i9h9", "b0c2", "c6c5", "a0b0", "c9e7"], 9),
            // 2.2 中炮进三兵对反宫马
            (["h2e2", "b9c7", "h0g2", "h7f7", "i0h0", "h9g7", "g3g4", "c6c5", "b0c2", "i9h9", "b2d2", "d9e8"], 8),
            // 2.3 中炮急进中兵对反宫马
            (["h2e2", "b9c7", "h0g2", "h7f7", "i0h0", "h9g7", "e3e4", "c9e7", "b0c2", "i9h9", "h0h6", "d9e8"], 7),
            // 2.4 五六炮对反宫马
            (["h2e2", "b9c7", "h0g2", "h7f7", "i0h0", "h9g7", "b0c2", "i9h9", "b2d2", "c6c5", "a0b0", "d9e8"], 8),

            // === 3. 顺手炮（4 套变例）===
            // 3.1 顺炮直车对横车
            (["h2e2", "h7e7", "h0g2", "h9g7", "i0h0", "i9i8", "b0c2", "i8d8", "a0b0", "b9c7", "g3g4", "d8d4"], 8),
            // 3.2 顺炮直车对缓开车
            (["h2e2", "h7e7", "h0g2", "h9g7", "i0h0", "b9c7", "h0h6", "i9h9", "b0c2", "c6c5", "c3c4", "a9b9"], 7),
            // 3.3 顺炮横车对直车
            (["h2e2", "h7e7", "h0g2", "h9g7", "i0i1", "i9h9", "i1d1", "b9c7", "b0c2", "h9h5", "g3g4", "d9e8"], 7),
            // 3.4 顺炮两头蛇
            (["h2e2", "h7e7", "h0g2", "h9g7", "i0h0", "i9h9", "c3c4", "c6c5", "g3g4", "b9c7", "b0c2", "a9b9"], 7),

            // === 4. 列手炮（2 套变例）===
            // 4.1 大列手炮
            (["h2e2", "b7e7", "h0g2", "b9c7", "i0h0", "a9b9", "b0c2", "h9g7", "c3c4", "c6c5", "a0b0", "d9e8"], 6),
            // 4.2 小列手炮
            (["h2e2", "b7e7", "h0g2", "h9g7", "i0h0", "b9c7", "b0c2", "a9b9", "g3g4", "g6g5", "b2d2", "d9e8"], 6),

            // === 5. 仙人指路（4 套变例）===
            // 5.1 仙人指路对卒底炮
            (["c3c4", "b7c7", "h2e2", "h9g7", "h0g2", "i9h9", "i0h0", "c9e7", "b0c2", "b9a7", "a0b0", "d9e8"], 9),
            // 5.2 仙人指路对挺卒（对兵局）
            (["c3c4", "c6c5", "b2e2", "h9g7", "b0c2", "i9h9", "a0b0", "b9c7", "h0g2", "g6g5", "i0h0", "c9e7"], 9),
            // 5.3 仙人指路对飞象
            (["c3c4", "c9e7", "h2e2", "h9g7", "h0g2", "i9h9", "i0h0", "b9c7", "b0c2", "c6c5", "a0b0", "d9e8"], 8),
            // 5.4 仙人指路对起马
            (["c3c4", "h9g7", "b2e2", "b9c7", "b0c2", "i9h9", "h0g2", "c6c5", "i0h0", "c9e7", "a0b0", "d9e8"], 8),

            // === 6. 飞相局（4 套变例）===
            // 6.1 飞相局对过宫炮
            (["g0e2", "h7d7", "h0g2", "h9g7", "i0h0", "i9h9", "c3c4", "c6c5", "b0c2", "b9c7", "a0b0", "c9e7"], 8),
            // 6.2 飞相局对左中炮
            (["g0e2", "b7e7", "h0g2", "b9c7", "b0c2", "a9b9", "i0h0", "h9g7", "c3c4", "c6c5", "b2d2", "d9e8"], 8),
            // 6.3 飞相局对右中炮
            (["g0e2", "h7e7", "b0c2", "h9g7", "a0b0", "i9h9", "h0g2", "b9c7", "g3g4", "g6g5", "i0h0", "d9e8"], 7),
            // 6.4 飞相局对进挺卒
            (["g0e2", "c6c5", "b0c2", "b9c7", "a0b0", "h9g7", "h0g2", "i9h9", "c3c4", "c9e7", "i0h0", "d9e8"], 7),

            // === 7. 起马局 / 过宫炮 / 仕角炮（3 套变例）===
            // 7.1 起马局转中炮
            (["h0g2", "c6c5", "h2e2", "h9g7", "i0h0", "i9h9", "b0c2", "b9c7", "c3c4", "c9e7", "a0b0", "d9e8"], 7),
            // 7.2 过宫炮对进马
            (["h2d2", "h9g7", "h0g2", "i9h9", "i0h0", "c6c5", "c3c4", "b9c7", "b0c2", "c9e7", "a0b0", "d9e8"], 7),
            // 7.3 仕角炮对右中炮
            (["b2d2", "h7e7", "b0c2", "h9g7", "a0b0", "i9h9", "h0g2", "b9c7", "c3c4", "c6c5", "i0h0", "c9e7"], 6)
        ]

        self.variationCount = lines.count * 2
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

    public var positionCount: Int {
        entries.count
    }

    /// 查询开局库推荐着法
    /// - Parameters:
    ///   - board: 当前棋盘状态
    ///   - maxPly: 允许查询的最大半回合数（中级 6，高级 10，大师 14）
    ///   - preferTop: true 时偏向高胜率主流定式，false 时按权重随机挑选增加趣味性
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
            // 在最高权重主流着法间少量随机，避免每盘完全雷同同时保证高胜率定式
            let topWeight = validCandidates[0].1
            let topTier = validCandidates.filter { $0.1 >= max(1, (topWeight * 7) / 10) }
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
