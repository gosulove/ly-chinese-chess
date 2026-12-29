import Foundation

/// 评估等级配置
public enum EvaluationProfile: Sendable {
    case materialOnly     // 初级：仅基础子力价值
    case materialAndPST   // 中级：子力 + 位置权重表（PST）
    case fullTactical     // 高级 / 大师 / 界面局面条：开中残局渐进权重 + 将帅安全 + 攻宫协同 + 机动性/蹩马腿 + 无根受攻惩罚
}

/// 中国象棋局面评估器（支持开中局与残局渐进权重插值，返回厘兵分值）
public enum XiangqiEvaluator {

    // MARK: - 基础子力价值（单位：厘兵，100 ≈ 1 兵，主要用于 MVV-LVA 与初级/中级）

    @inlinable
    public static func baseValue(of type: PieceType) -> Int {
        switch type {
        case .general:  return 10_000
        case .chariot:  return 920
        case .cannon:   return 450
        case .horse:    return 410
        case .elephant: return 200
        case .advisor:  return 200
        case .pawn:     return 100
        }
    }

    /// 开中局子力价值
    @inline(__always)
    private static func midgameValue(of type: PieceType) -> Int {
        switch type {
        case .general:  return 10_000
        case .chariot:  return 920
        case .cannon:   return 470
        case .horse:    return 395
        case .elephant: return 210
        case .advisor:  return 215
        case .pawn:     return 95
        }
    }

    /// 残局子力价值（马升值、过河兵大幅升值、炮随炮架减少微降）
    @inline(__always)
    private static func endgameValue(of type: PieceType) -> Int {
        switch type {
        case .general:  return 10_000
        case .chariot:  return 960
        case .cannon:   return 415
        case .horse:    return 450
        case .elephant: return 195
        case .advisor:  return 205
        case .pawn:     return 115
        }
    }

    // MARK: - 位置权重表（红方视角 9×10，rank 0 为黑底线，rank 9 为红底线；黑方上下镜像）

    private static let chariotPST: [Int] = [
        14, 16, 14, 22, 18, 22, 14, 16, 14,
        18, 22, 20, 28, 30, 28, 20, 22, 18,
        14, 14, 14, 22, 20, 22, 14, 14, 14,
        14, 20, 18, 26, 24, 26, 18, 20, 14,
        12, 16, 14, 22, 20, 22, 14, 16, 12,
        12, 18, 16, 22, 20, 22, 16, 18, 12,
         6, 12, 10, 16, 14, 16, 10, 12,  6,
         4,  8,  6, 14, 12, 14,  6,  8,  4,
         8,  6,  8, 16,  8, 16,  8,  6,  8,
        -4, 10,  6, 14, 12, 14,  6, 10, -4
    ]

    private static let horsePST: [Int] = [
         4,  8, 18, 14,  4, 14, 18,  8,  4,
         4, 12, 32, 20,  8, 20, 32, 12,  4,
        12, 16, 20, 26, 20, 26, 20, 16, 12,
         8, 24, 20, 26, 22, 26, 20, 24,  8,
         6, 16, 16, 20, 18, 20, 16, 16,  6,
         4, 12, 16, 14, 14, 14, 16, 12,  4,
         2,  6,  8,  8, 10,  8,  8,  6,  2,
         4,  2,  8,  8,  4,  8,  8,  2,  4,
         0,  2,  4,  4, -2,  4,  4,  2,  0,
        -2, -6,  0,  0,  0,  0,  0, -6, -2
    ]

    private static let cannonPST: [Int] = [
        10,  6,  2, -6, -10, -6,  2,  6, 10,
         4,  4,  2, -2, -12, -2,  2,  4,  4,
         2,  2,  0, -8,  -6, -8,  0,  2,  2,
         0,  0, -2,  6,  14,  6, -2,  0,  0,
         0,  0,  0,  4,  10,  4,  0,  0,  0,
        -2,  0,  4,  4,   8,  4,  4,  0, -2,
         0,  0,  0,  4,   6,  4,  0,  0,  0,
         4,  0,  8,  8,  16,  8,  8,  0,  4,
         0,  2,  4,  6,   8,  6,  4,  2,  0,
         0,  0,  2,  6,   6,  6,  2,  0,  0
    ]

    private static let pawnPST: [Int] = [
         0,  3,  6,  10,  14,  10,  6,  3,  0,
        18, 38, 60,  88, 128,  88, 60, 38, 18,
        14, 28, 46,  68,  88,  68, 46, 28, 14,
        10, 22, 32,  38,  44,  38, 32, 22, 10,
         6, 14, 20,  22,  24,  22, 20, 14,  6,
         2,  0,  8,   0,  10,   0,  8,  0,  2,
         0,  0, -2,   0,   4,   0, -2,  0,  0,
         0,  0,  0,   0,   0,   0,  0,  0,  0,
         0,  0,  0,   0,   0,   0,  0,  0,  0,
         0,  0,  0,   0,   0,   0,  0,  0,  0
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
         0, 0, 0,  0, 26,  0, 0, 0, 0,
         0, 0, 0, 20,  0, 20, 0, 0, 0
    ]

    private static let elephantPST: [Int] = [
         0, 0,  0, 0,  0, 0,  0, 0,  0,
         0, 0,  0, 0,  0, 0,  0, 0,  0,
         0, 0,  0, 0,  0, 0,  0, 0,  0,
         0, 0,  0, 0,  0, 0,  0, 0,  0,
         0, 0,  0, 0,  0, 0,  0, 0,  0,
         0, 0, 18, 0,  0, 0, 18, 0,  0,
         0, 0,  0, 0,  0, 0,  0, 0,  0,
        16, 0,  0, 0, 26, 0,  0, 0, 16,
         0, 0,  0, 0,  0, 0,  0, 0,  0,
         0, 0, 20, 0,  0, 0, 20, 0,  0
    ]

    private static let generalPST: [Int] = [
        0, 0, 0,  0,  0,  0, 0, 0, 0,
        0, 0, 0,  0,  0,  0, 0, 0, 0,
        0, 0, 0,  0,  0,  0, 0, 0, 0,
        0, 0, 0,  0,  0,  0, 0, 0, 0,
        0, 0, 0,  0,  0,  0, 0, 0, 0,
        0, 0, 0,  0,  0,  0, 0, 0, 0,
        0, 0, 0,  0,  0,  0, 0, 0, 0,
        0, 0, 0, -6, -4, -6, 0, 0, 0,
        0, 0, 0,  2,  4,  2, 0, 0, 0,
        0, 0, 0,  6, 14,  6, 0, 0, 0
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

    // MARK: - 综合局面评分（区分开中局与残局权重）

    /// 返回红方视角的评分（正数表示红方占优，负数表示黑方占优）
    public static func evaluateRedPerspective(board: XiangqiBoard, profile: EvaluationProfile) -> Int {
        // 初级 / 中级：保持快速轻量评估
        if profile != .fullTactical {
            var score = 0
            for idx in 0..<BoardPosition.totalSquares {
                guard let piece = board.squares[idx] else { continue }
                let file = idx % 9
                let rank = idx / 9
                let sign = (piece.color == .red) ? 1 : -1
                var pieceScore = baseValue(of: piece.type)
                if piece.type == .pawn {
                    let crossed = (piece.color == .red) ? (rank <= 4) : (rank >= 5)
                    if crossed {
                        pieceScore += (profile == .materialOnly) ? 70 : 90
                    }
                }
                if profile == .materialAndPST {
                    pieceScore += pstBonus(for: piece, file: file, rank: rank)
                }
                score += sign * pieceScore
            }
            return score
        }

        // 高级 / 大师 / 局面条：开中局 + 残局双阶段渐进评估
        var mgScore = 0
        var egScore = 0
        var phase = 0 // 最大 24（双方各 2车×4 + 2马×2 + 2炮×2 = 32 -> 钳制到 24）

        var redAdvisors = 0
        var blackAdvisors = 0
        var redElephants = 0
        var blackElephants = 0
        var redHorses = 0
        var blackHorses = 0
        var redCannons = 0
        var blackCannons = 0
        var redChariots = 0
        var blackChariots = 0

        // 统计靠近敌方九宫格的进攻子力数（协同攻杀）
        var redPalaceAttackers = 0
        var blackPalaceAttackers = 0
        // 同列/同行炮针对敌将计数（检测重炮威胁）
        var redCannonsOnEnemyGeneralLine = 0
        var blackCannonsOnEnemyGeneralLine = 0

        let redGenIdx = board.generalIndex(for: .red)
        let blackGenIdx = board.generalIndex(for: .black)
        let redGenF = redGenIdx >= 0 ? (redGenIdx % 9) : 4
        let redGenR = redGenIdx >= 0 ? (redGenIdx / 9) : 9
        let blackGenF = blackGenIdx >= 0 ? (blackGenIdx % 9) : 4
        let blackGenR = blackGenIdx >= 0 ? (blackGenIdx / 9) : 0

        for idx in 0..<BoardPosition.totalSquares {
            guard let piece = board.squares[idx] else { continue }
            let file = idx % 9
            let rank = idx / 9
            let isRed = (piece.color == .red)
            let sign = isRed ? 1 : -1

            var mg = midgameValue(of: piece.type) + pstBonus(for: piece, file: file, rank: rank)
            var eg = endgameValue(of: piece.type) + pstBonus(for: piece, file: file, rank: rank)

            let enemyGenF = isRed ? blackGenF : redGenF
            let enemyGenR = isRed ? blackGenR : redGenR
            let distToEnemyGen = abs(file - enemyGenF) + abs(rank - enemyGenR)

            switch piece.type {
            case .chariot:
                phase += 4
                if isRed { redChariots += 1 } else { blackChariots += 1 }
                let mob = chariotMobilityBonus(board: board, file: file, rank: rank)
                mg += mob
                eg += (mob * 5) / 4
                // 占肋道（3/5列）或深入敌阵二/三线
                if file == 3 || file == 5 {
                    mg += 14
                    eg += 12
                }
                let onEnemyTerritory = isRed ? (rank <= 4) : (rank >= 5)
                if onEnemyTerritory {
                    mg += 14
                    eg += 18
                }
                // 靠近敌方九宫格攻击压力
                if distToEnemyGen <= 3 || (file >= 2 && file <= 6 && (isRed ? rank <= 2 : rank >= 7)) {
                    mg += 26
                    eg += 20
                    if isRed { redPalaceAttackers += 1 } else { blackPalaceAttackers += 1 }
                }
                // 无根受攻检查
                if isHangingMajorPiece(board: board, piece: piece, file: file, rank: rank) {
                    mg -= 55
                    eg -= 65
                }

            case .horse:
                phase += 2
                if isRed { redHorses += 1 } else { blackHorses += 1 }
                let (horseMob, blockedLegs) = horseMobilityAndBlockedLegs(board: board, color: piece.color, file: file, rank: rank)
                mg += horseMob * 4
                eg += horseMob * 5
                // 惩罚被憋死的马（蹩马腿）
                if blockedLegs >= 3 || horseMob <= 1 {
                    mg -= 36
                    eg -= 42
                } else {
                    mg -= blockedLegs * 9
                    eg -= blockedLegs * 11
                }
                // 卧槽马 / 挂角马 / 逼近九宫
                let nearPalace = (file >= 2 && file <= 6) && (isRed ? (rank >= 1 && rank <= 3) : (rank >= 6 && rank <= 8))
                if nearPalace {
                    mg += 28
                    eg += 34
                    if isRed { redPalaceAttackers += 1 } else { blackPalaceAttackers += 1 }
                }
                if isHangingMajorPiece(board: board, piece: piece, file: file, rank: rank) {
                    mg -= 42
                    eg -= 48
                }

            case .cannon:
                phase += 2
                if isRed { redCannons += 1 } else { blackCannons += 1 }
                let (mountBonus, threatensGeneralLine) = cannonTacticalBonus(
                    board: board,
                    color: piece.color,
                    file: file,
                    rank: rank,
                    enemyGenF: enemyGenF,
                    enemyGenR: enemyGenR
                )
                mg += mountBonus
                eg += (mountBonus * 3) / 4
                // 沉底炮威胁（在敌方底线且与敌将同行）
                let onEnemyBackRank = isRed ? (rank == 0) : (rank == 9)
                if onEnemyBackRank {
                    mg += 22
                    eg += 14
                }
                if threatensGeneralLine {
                    if isRed {
                        redCannonsOnEnemyGeneralLine += 1
                        redPalaceAttackers += 1
                    } else {
                        blackCannonsOnEnemyGeneralLine += 1
                        blackPalaceAttackers += 1
                    }
                }
                if isHangingMajorPiece(board: board, piece: piece, file: file, rank: rank) {
                    mg -= 42
                    eg -= 46
                }

            case .pawn:
                let crossed = isRed ? (rank <= 4) : (rank >= 5)
                let onEnemyBackRank = isRed ? (rank == 0) : (rank == 9)
                if crossed {
                    if onEnemyBackRank {
                        // 老兵：中局略失活力，残局若贴近九宫仍具控制力
                        mg += 55
                        eg += (file >= 3 && file <= 5) ? 115 : 80
                    } else {
                        mg += 92
                        eg += 165
                    }
                    let (pawnMg, pawnEg, nearEnemyPalace) = advancedPawnBonus(board: board, color: piece.color, file: file, rank: rank)
                    mg += pawnMg
                    eg += pawnEg
                    if nearEnemyPalace {
                        if isRed { redPalaceAttackers += 1 } else { blackPalaceAttackers += 1 }
                    }
                }

            case .advisor:
                if isRed { redAdvisors += 1 } else { blackAdvisors += 1 }

            case .elephant:
                if isRed { redElephants += 1 } else { blackElephants += 1 }

            case .general:
                // 露帅（离底线）在开中局易受车炮攻杀，残局适当上移则无妨
                let offBackRank = isRed ? (rank < 9) : (rank > 0)
                if offBackRank {
                    mg -= 18
                }
            }

            mgScore += sign * mg
            egScore += sign * eg
        }

        // 1. 护将与将帅安全评估（缺士/缺象/露帅/铁门栓/重炮惩罚）
        let blackAttackPower = blackChariots * 3 + blackCannons * 2 + blackHorses * 2
        let redAttackPower = redChariots * 3 + redCannons * 2 + redHorses * 2

        // 红方防御完整度
        if redAdvisors == 2 && redElephants == 2 {
            mgScore += 34
            egScore += 22
        } else {
            if redAdvisors == 0 && blackAttackPower >= 3 {
                mgScore -= 56
                egScore -= 42
            } else if redAdvisors == 1 && blackAttackPower >= 4 {
                mgScore -= 18
            }
            if redElephants == 0 && blackAttackPower >= 3 {
                mgScore -= 34
                egScore -= 24
            }
        }
        // 黑方防御完整度
        if blackAdvisors == 2 && blackElephants == 2 {
            mgScore -= 34
            egScore -= 22
        } else {
            if blackAdvisors == 0 && redAttackPower >= 3 {
                mgScore += 56
                egScore += 42
            } else if blackAdvisors == 1 && redAttackPower >= 4 {
                mgScore += 18
            }
            if blackElephants == 0 && redAttackPower >= 3 {
                mgScore += 34
                egScore += 24
            }
        }

        // 重炮威胁奖励（两炮同时瞄准敌将同行/同列）
        if redCannonsOnEnemyGeneralLine >= 2 {
            mgScore += 48
            egScore += 32
        }
        if blackCannonsOnEnemyGeneralLine >= 2 {
            mgScore -= 48
            egScore -= 32
        }

        // 多子协同攻宫（车马炮兵联手逼宫）
        if redPalaceAttackers >= 3 {
            mgScore += 58
            egScore += 38
        } else if redPalaceAttackers == 2 {
            mgScore += 24
            egScore += 16
        }
        if blackPalaceAttackers >= 3 {
            mgScore -= 58
            egScore -= 38
        } else if blackPalaceAttackers == 2 {
            mgScore -= 24
            egScore -= 16
        }

        // 2. 残局马炮配合奖励（有马有炮攻防弹性高）
        if redHorses >= 1 && redCannons >= 1 {
            egScore += 28
        }
        if blackHorses >= 1 && blackCannons >= 1 {
            egScore -= 28
        }

        // 3. 按当前子力阶段在开中局与残局分值间平滑插值
        let clampedPhase = min(24, phase)
        return (mgScore * clampedPhase + egScore * (24 - clampedPhase)) / 24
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
        return min(openSquares * 3, 42)
    }

    /// 统计马的可用跳点与被蹩马腿数量
    private static func horseMobilityAndBlockedLegs(
        board: XiangqiBoard,
        color: PieceColor,
        file: Int,
        rank: Int
    ) -> (mobility: Int, blockedLegs: Int) {
        let legs: [(df: Int, dr: Int, targets: [(Int, Int)])] = [
            (0, -1, [(-1, -2), (1, -2)]),
            (0,  1, [(-1,  2), (1,  2)]),
            (-1, 0, [(-2, -1), (-2, 1)]),
            (1,  0, [(2,  -1), (2,  1)])
        ]
        var mobility = 0
        var blocked = 0
        for leg in legs {
            let lf = file + leg.df
            let lr = rank + leg.dr
            if lf < 0 || lf >= 9 || lr < 0 || lr >= 10 {
                continue
            }
            if board.squares[lr * 9 + lf] != nil {
                blocked += 1
                continue
            }
            for (tdf, tdr) in leg.targets {
                let tf = file + tdf
                let tr = rank + tdr
                if tf >= 0 && tf < 9 && tr >= 0 && tr < 10 {
                    if let occ = board.squares[tr * 9 + tf], occ.color == color {
                        continue
                    }
                    mobility += 1
                }
            }
        }
        return (mobility, blocked)
    }

    private static func cannonTacticalBonus(
        board: XiangqiBoard,
        color: PieceColor,
        file: Int,
        rank: Int,
        enemyGenF: Int,
        enemyGenR: Int
    ) -> (bonus: Int, threatensGeneralLine: Bool) {
        var bonus = 0
        var threatens = false

        // 炮与敌将同列（中炮 / 铁门栓 / 闷宫势）
        if file == enemyGenF {
            let minR = min(rank, enemyGenR)
            let maxR = max(rank, enemyGenR)
            var between = 0
            if maxR - minR > 1 {
                for r in (minR + 1)..<maxR where board.squares[r * 9 + file] != nil {
                    between += 1
                }
            }
            if between == 1 {
                bonus += 38
                threatens = true
            } else if between == 2 {
                bonus += 18
                threatens = true
            } else if between == 0 {
                // 空头炮（极强攻杀势）
                bonus += 42
                threatens = true
            }
        }

        // 炮与敌将同行（沉底炮 / 侧翼炮）
        if rank == enemyGenR {
            let minF = min(file, enemyGenF)
            let maxF = max(file, enemyGenF)
            var between = 0
            if maxF - minF > 1 {
                for f in (minF + 1)..<maxF where board.squares[rank * 9 + f] != nil {
                    between += 1
                }
            }
            if between == 1 {
                bonus += 28
                threatens = true
            } else if between == 0 {
                bonus += 22
                threatens = true
            }
        }
        return (bonus, threatens)
    }

    private static func advancedPawnBonus(
        board: XiangqiBoard,
        color: PieceColor,
        file: Int,
        rank: Int
    ) -> (mg: Int, eg: Int, nearPalace: Bool) {
        var mg = 0
        var eg = 0
        var nearPalace = false

        if file >= 3 && file <= 5 {
            if (color == .red && rank >= 1 && rank <= 3) || (color == .black && rank >= 6 && rank <= 8) {
                mg += 26
                eg += 46
                nearPalace = true
            }
        }
        // 联兵（左右相邻己方过河兵互相保护）
        if file > 0, let left = board.squares[rank * 9 + (file - 1)], left.color == color && left.type == .pawn {
            mg += 16
            eg += 28
        }
        if file < 8, let right = board.squares[rank * 9 + (file + 1)], right.color == color && right.type == .pawn {
            mg += 16
            eg += 28
        }
        return (mg, eg, nearPalace)
    }

    /// 快速判断车/马/炮是否处于“受敌方直接攻击且无己方保护”的悬子状态
    private static func isHangingMajorPiece(
        board: XiangqiBoard,
        piece: Piece,
        file: Int,
        rank: Int
    ) -> Bool {
        let enemy = piece.color.opposite
        guard isSquareAttackedQuick(board: board, file: file, rank: rank, by: enemy) else {
            return false
        }
        return !isSquareAttackedQuick(board: board, file: file, rank: rank, by: piece.color)
    }

    /// 轻量级攻击/护卫快速射线检测（仅检测车、炮、马、过河兵，保持极高评估速度）
    private static func isSquareAttackedQuick(
        board: XiangqiBoard,
        file: Int,
        rank: Int,
        by attacker: PieceColor
    ) -> Bool {
        // 1. 直线扫描（车与炮）
        let dirs: [(Int, Int)] = [(0, -1), (0, 1), (-1, 0), (1, 0)]
        for (df, dr) in dirs {
            var f = file + df
            var r = rank + dr
            var jumped = false
            while f >= 0 && f < 9 && r >= 0 && r < 10 {
                if let p = board.squares[r * 9 + f] {
                    if !jumped {
                        if p.color == attacker && p.type == .chariot {
                            return true
                        }
                        jumped = true
                    } else {
                        if p.color == attacker && p.type == .cannon {
                            return true
                        }
                        break
                    }
                }
                f += df
                r += dr
            }
        }

        // 2. 马攻击（反向检测马脚）
        let knightChecks: [(df: Int, dr: Int, legF: Int, legR: Int)] = [
            (-1, -2, -1, -1), (1, -2, 1, -1),
            (-1,  2, -1,  1), (1,  2, 1,  1),
            (-2, -1, -1, -1), (-2, 1, -1, 1),
            (2,  -1,  1, -1), (2,  1,  1, 1)
        ]
        for k in knightChecks {
            let kf = file + k.df
            let kr = rank + k.dr
            if kf >= 0 && kf < 9 && kr >= 0 && kr < 10,
               let p = board.squares[kr * 9 + kf],
               p.color == attacker && p.type == .horse {
                if board.squares[(rank + k.legR) * 9 + (file + k.legF)] == nil {
                    return true
                }
            }
        }

        // 3. 兵/卒攻击
        let pawnSourceRank = (attacker == .red) ? (rank + 1) : (rank - 1)
        if pawnSourceRank >= 0 && pawnSourceRank < 10,
           let p = board.squares[pawnSourceRank * 9 + file],
           p.color == attacker && p.type == .pawn {
            return true
        }
        let targetOnEnemySideForAttacker = (attacker == .red) ? (rank <= 4) : (rank >= 5)
        if targetOnEnemySideForAttacker {
            if file > 0, let p = board.squares[rank * 9 + (file - 1)], p.color == attacker && p.type == .pawn {
                return true
            }
            if file < 8, let p = board.squares[rank * 9 + (file + 1)], p.color == attacker && p.type == .pawn {
                return true
            }
        }

        return false
    }
}
