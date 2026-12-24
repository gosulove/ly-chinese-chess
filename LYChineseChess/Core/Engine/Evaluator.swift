import Foundation

/// 评估等级配置
public enum EvaluationProfile: Sendable {
    case materialOnly     // 初级：仅基础子力价值
    case materialAndPST   // 中级：子力 + 位置权重表（PST）
    case fullTactical     // 高级 / 界面局面条：子力 + PST + 机动性/护将/炮架/兵过河奖励
}

/// 中国象棋局面评估器（返回以当前行棋方视角或红方视角的厘兵分值）
public enum XiangqiEvaluator {

    // MARK: - 基础子力价值（单位：厘兵，100 ≈ 1 兵）

    @inlinable
    public static func baseValue(of type: PieceType) -> Int {
        switch type {
        case .general:  return 10_000
        case .chariot:  return 900
        case .cannon:   return 450
        case .horse:    return 400
        case .elephant: return 200
        case .advisor:  return 200
        case .pawn:     return 100
        }
    }

    // MARK: - 位置权重表（红方视角 9×10，rank 0 为黑底线，rank 9 为红底线；黑方上下镜像）

    private static let chariotPST: [Int] = [
        14, 14, 12, 18, 16, 18, 12, 14, 14,
        16, 20, 18, 24, 26, 24, 18, 20, 16,
        12, 12, 12, 18, 18, 18, 12, 12, 12,
        12, 18, 16, 22, 22, 22, 16, 18, 12,
        12, 14, 12, 18, 18, 18, 12, 14, 12,
        12, 16, 14, 20, 20, 20, 14, 16, 12,
         6, 10,  8, 14, 14, 14,  8, 10,  6,
         4,  8,  6, 14, 12, 14,  6,  8,  4,
         8,  4,  8, 16,  8, 16,  8,  4,  8,
        -2, 10,  6, 14, 12, 14,  6, 10, -2
    ]

    private static let horsePST: [Int] = [
         4,  8, 16, 12,  4, 12, 16,  8,  4,
         4, 10, 28, 16,  8, 16, 28, 10,  4,
        12, 14, 16, 20, 18, 20, 16, 14, 12,
         8, 24, 18, 24, 20, 24, 18, 24,  8,
         6, 16, 14, 18, 16, 18, 14, 16,  6,
         4, 12, 16, 14, 12, 14, 16, 12,  4,
         2,  6,  8,  6, 10,  6,  8,  6,  2,
         4,  2,  8,  8,  4,  8,  8,  2,  4,
         0,  2,  4,  4, -2,  4,  4,  2,  0,
         0, -4,  0,  0,  0,  0,  0, -4,  0
    ]

    private static let cannonPST: [Int] = [
         6,  4,  0, -10, -12, -10,  0,  4,  6,
         2,  2,  0,  -4, -14,  -4,  0,  2,  2,
         2,  2,  0, -10,  -8, -10,  0,  2,  2,
         0,  0, -2,   4,  10,   4, -2,  0,  0,
         0,  0,  0,   2,   8,   2,  0,  0,  0,
        -2,  0,  4,   2,   6,   2,  4,  0, -2,
         0,  0,  0,   2,   4,   2,  0,  0,  0,
         4,  0,  8,   6,  10,   6,  8,  0,  4,
         0,  2,  4,   6,   6,   6,  4,  2,  0,
         0,  0,  2,   6,   6,   6,  2,  0,  0
    ]

    private static let pawnPST: [Int] = [
         0,  3,  6,  9, 12,  9,  6,  3,  0,
        18, 36, 56, 80, 120, 80, 56, 36, 18,
        14, 26, 42, 60,  80, 60, 42, 26, 14,
        10, 20, 30, 34,  40, 34, 30, 20, 10,
         6, 12, 18, 18,  20, 18, 18, 12,  6,
         2,  0,  8,  0,   8,  0,  8,  0,  2,
         0,  0, -2,  0,   4,  0, -2,  0,  0,
         0,  0,  0,  0,   0,  0,  0,  0,  0,
         0,  0,  0,  0,   0,  0,  0,  0,  0,
         0,  0,  0,  0,   0,  0,  0,  0,  0
    ]

    private static let advisorPST: [Int] = [
         0, 0, 0,  0,  0,  0, 0, 0, 0,
         0, 0, 0,  0,  0,  0, 0, 0, 0,
         0, 0, 0,  0,  0,  0, 0, 0, 0,
         0, 0, 0,  0,  0,  0, 0, 0, 0,
         0, 0, 0,  0,  0,  0, 0, 0, 0,
         0, 0, 0,  0,  0,  0, 0, 0, 0,
         0, 0, 0,  0,  0,  0, 0, 0, 0,
         0, 0, 0, 20,  0, 20, 0, 0, 0,
         0, 0, 0,  0, 24,  0, 0, 0, 0,
         0, 0, 0, 20,  0, 20, 0, 0, 0
    ]

    private static let elephantPST: [Int] = [
         0, 0,  0, 0,  0, 0,  0, 0, 0,
         0, 0,  0, 0,  0, 0,  0, 0, 0,
         0, 0,  0, 0,  0, 0,  0, 0, 0,
         0, 0,  0, 0,  0, 0,  0, 0, 0,
         0, 0,  0, 0,  0, 0,  0, 0, 0,
         0, 0, 18, 0,  0, 0, 18, 0, 0,
         0, 0,  0, 0,  0, 0,  0, 0, 0,
        16, 0,  0, 0, 24, 0,  0, 0, 16,
         0, 0,  0, 0,  0, 0,  0, 0, 0,
         0, 0, 20, 0,  0, 0, 20, 0, 0
    ]

    private static let generalPST: [Int] = [
        0, 0, 0,  0,  0,  0, 0, 0, 0,
        0, 0, 0,  0,  0,  0, 0, 0, 0,
        0, 0, 0,  0,  0,  0, 0, 0, 0,
        0, 0, 0,  0,  0,  0, 0, 0, 0,
        0, 0, 0,  0,  0,  0, 0, 0, 0,
        0, 0, 0,  0,  0,  0, 0, 0, 0,
        0, 0, 0,  0,  0,  0, 0, 0, 0,
        0, 0, 0, -4, -2, -4, 0, 0, 0,
        0, 0, 0,  2,  4,  2, 0, 0, 0,
        0, 0, 0,  6, 12,  6, 0, 0, 0
    ]

    @inline(__always)
    private static func pstBonus(for piece: Piece, file: Int, rank: Int) -> Int {
        let lookupRank = (piece.color == .red) ? rank : (9 - rank)
        let idx = lookupRank * 9 + file
        switch piece.type {
        case .chariot:  return chariotPST[idx]
        case .horse:    return horsePST[idx]
        case .cannon:   return cannonPST[idx]
        case .pawn:     return pawnPST[idx]
        case .advisor:  return advisorPST[idx]
        case .elephant: return elephantPST[idx]
        case .general:  return generalPST[idx]
        }
    }

    // MARK: - 综合局面评分

    /// 返回红方视角的评分（正数表示红方占优，负数表示黑方占优）
    public static func evaluateRedPerspective(board: XiangqiBoard, profile: EvaluationProfile) -> Int {
        var score = 0

        var redAdvisors = 0
        var blackAdvisors = 0
        var redElephants = 0
        var blackElephants = 0
        var totalPieces = 0

        for idx in 0..<BoardPosition.totalSquares {
            guard let piece = board.squares[idx] else { continue }
            totalPieces += 1
            let file = idx % 9
            let rank = idx / 9
            let sign = (piece.color == .red) ? 1 : -1

            var pieceScore = baseValue(of: piece.type)

            // 过河兵在所有模式下都享有基础过河增值
            if piece.type == .pawn {
                let crossed = (piece.color == .red) ? (rank <= 4) : (rank >= 5)
                if crossed {
                    pieceScore += (profile == .materialOnly) ? 70 : 90
                }
            }

            if profile != .materialOnly {
                pieceScore += pstBonus(for: piece, file: file, rank: rank)
            }

            if profile == .fullTactical {
                switch piece.type {
                case .advisor:
                    if piece.color == .red { redAdvisors += 1 } else { blackAdvisors += 1 }
                case .elephant:
                    if piece.color == .red { redElephants += 1 } else { blackElephants += 1 }
                case .chariot:
                    // 车机动性与霸王车/肋道控制奖励
                    pieceScore += chariotMobilityBonus(board: board, file: file, rank: rank)
                case .cannon:
                    // 中炮/对将炮架战术奖励
                    pieceScore += cannonMountBonus(board: board, color: piece.color, file: file, rank: rank)
                case .pawn:
                    // 联兵过河逼宫奖励
                    pieceScore += advancedPawnBonus(board: board, color: piece.color, file: file, rank: rank)
                case .horse, .general:
                    break
                }
            }

            score += sign * pieceScore
        }

        if profile == .fullTactical {
            // 护将完整度奖励（士象全在开中局价值显著）
            if redAdvisors == 2 && redElephants == 2 {
                score += 28
            } else if redAdvisors == 0 {
                score -= 32
            }
            if blackAdvisors == 2 && blackElephants == 2 {
                score -= 28
            } else if blackAdvisors == 0 {
                score += 32
            }

            // 残局马升值、炮微调（棋盘子力越少，炮架越稀缺）
            if totalPieces <= 16 {
                for case let p? in board.squares {
                    let sign = (p.color == .red) ? 1 : -1
                    if p.type == .horse {
                        score += sign * 24
                    } else if p.type == .cannon {
                        score -= sign * 18
                    }
                }
            }
        }

        return score
    }

    /// 返回当前行棋方视角的评分（供 Alpha-Beta Negamax 搜索使用）
    @inlinable
    public static func evaluate(board: XiangqiBoard, profile: EvaluationProfile) -> Int {
        let redScore = evaluateRedPerspective(board: board, profile: profile)
        return (board.sideToMove == .red) ? redScore : -redScore
    }

    /// 供对局界面局面评估条显示的数值（红方视角，单位约合“兵”，例如 +0.4 / -1.6）
    public static func displayScoreForRed(board: XiangqiBoard) -> Double {
        let centipawns = evaluateRedPerspective(board: board, profile: .fullTactical)
        let scaled = Double(centipawns) / 150.0
        return min(max(scaled, -15.0), 15.0)
    }

    // MARK: - 高级战术特征辅助

    private static func chariotMobilityBonus(board: XiangqiBoard, file: Int, rank: Int) -> Int {
        var openSquares = 0
        // 纵向扫描
        var r = rank - 1
        while r >= 0 {
            if board.squares[r * 9 + file] != nil { break }
            openSquares += 1
            r -= 1
        }
        r = rank + 1
        while r < 10 {
            if board.squares[r * 9 + file] != nil { break }
            openSquares += 1
            r += 1
        }
        // 横向扫描
        var f = file - 1
        while f >= 0 {
            if board.squares[rank * 9 + f] != nil { break }
            openSquares += 1
            f -= 1
        }
        f = file + 1
        while f < 9 {
            if board.squares[rank * 9 + f] != nil { break }
            openSquares += 1
            f += 1
        }
        return min(openSquares * 3, 36)
    }

    private static func cannonMountBonus(board: XiangqiBoard, color: PieceColor, file: Int, rank: Int) -> Int {
        let enemyGeneralIdx = board.generalIndex(for: color.opposite)
        guard enemyGeneralIdx >= 0 else { return 0 }
        let egf = enemyGeneralIdx % 9
        let egr = enemyGeneralIdx / 9

        var bonus = 0
        // 炮与敌将同列（如中炮/铁门栓势）且中间恰好有一个炮架
        if file == egf {
            let minR = min(rank, egr)
            let maxR = max(rank, egr)
            var between = 0
            if maxR - minR > 1 {
                for r in (minR + 1)..<maxR where board.squares[r * 9 + file] != nil {
                    between += 1
                }
            }
            if between == 1 {
                bonus += 32
            } else if between == 2 {
                bonus += 14
            }
        }
        // 炮与敌将同行且中间有炮架（侧翼攻势）
        if rank == egr {
            let minF = min(file, egf)
            let maxF = max(file, egf)
            var between = 0
            if maxF - minF > 1 {
                for f in (minF + 1)..<maxF where board.squares[rank * 9 + f] != nil {
                    between += 1
                }
            }
            if between == 1 {
                bonus += 20
            }
        }
        return bonus
    }

    private static func advancedPawnBonus(board: XiangqiBoard, color: PieceColor, file: Int, rank: Int) -> Int {
        let crossed = (color == .red) ? (rank <= 4) : (rank >= 5)
        guard crossed else { return 0 }
        var bonus = 0
        // 逼近九宫加分
        if file >= 3 && file <= 5 {
            if (color == .red && rank >= 1 && rank <= 3) || (color == .black && rank >= 6 && rank <= 8) {
                bonus += 24
            }
        }
        // 联兵（左右相邻己方过河兵互相保护）
        if file > 0, let left = board.squares[rank * 9 + (file - 1)], left.color == color && left.type == .pawn {
            bonus += 14
        }
        if file < 8, let right = board.squares[rank * 9 + (file + 1)], right.color == color && right.type == .pawn {
            bonus += 14
        }
        return bonus
    }
}
