package com.leongyutrading.lychinesechess.core.engine

import com.leongyutrading.lychinesechess.core.model.BoardPos
import com.leongyutrading.lychinesechess.core.model.Piece
import com.leongyutrading.lychinesechess.core.model.PieceColor
import com.leongyutrading.lychinesechess.core.model.PieceType
import kotlin.math.abs
import kotlin.math.max
import kotlin.math.min

enum class EvaluationProfile {
    MATERIAL_ONLY,
    MATERIAL_AND_PST,
    FULL_TACTICAL
}

/**
 * 中国象棋局面评估器（与 iOS 端算法权重完全一致）
 * 支持开中局与残局渐进权重、将帅安全与攻宫协同、蹩马腿惩罚、重炮/沉底炮/空头炮及无根受攻大子检测
 */
object XiangqiEvaluator {
    fun baseValue(type: PieceType): Int = when (type) {
        PieceType.GENERAL -> 10_000
        PieceType.CHARIOT -> 920
        PieceType.CANNON -> 450
        PieceType.HORSE -> 410
        PieceType.ELEPHANT -> 200
        PieceType.ADVISOR -> 200
        PieceType.PAWN -> 100
    }

    private fun midgameValue(type: PieceType): Int = when (type) {
        PieceType.GENERAL -> 10_000
        PieceType.CHARIOT -> 920
        PieceType.CANNON -> 470
        PieceType.HORSE -> 395
        PieceType.ELEPHANT -> 210
        PieceType.ADVISOR -> 215
        PieceType.PAWN -> 95
    }

    private fun endgameValue(type: PieceType): Int = when (type) {
        PieceType.GENERAL -> 10_000
        PieceType.CHARIOT -> 960
        PieceType.CANNON -> 415
        PieceType.HORSE -> 450
        PieceType.ELEPHANT -> 195
        PieceType.ADVISOR -> 205
        PieceType.PAWN -> 115
    }

    private val chariotPST = intArrayOf(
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
    )

    private val horsePST = intArrayOf(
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
    )

    private val cannonPST = intArrayOf(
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
    )

    private val pawnPST = intArrayOf(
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
    )

    private val advisorPST = intArrayOf(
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
    )

    private val elephantPST = intArrayOf(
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
    )

    private val generalPST = intArrayOf(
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
    )

    private fun pstBonus(piece: Piece, col: Int, row: Int): Int {
        val lookupRow = if (piece.color == PieceColor.RED) row else (9 - row)
        val idx = lookupRow * 9 + col
        return when (piece.type) {
            PieceType.CHARIOT -> chariotPST[idx]
            PieceType.HORSE -> horsePST[idx]
            PieceType.CANNON -> cannonPST[idx]
            PieceType.PAWN -> pawnPST[idx]
            PieceType.ADVISOR -> advisorPST[idx]
            PieceType.ELEPHANT -> elephantPST[idx]
            PieceType.GENERAL -> generalPST[idx]
        }
    }

    fun evaluateRedPerspective(board: XiangqiBoard, profile: EvaluationProfile): Int {
        if (profile != EvaluationProfile.FULL_TACTICAL) {
            var score = 0
            for (idx in 0 until BoardPos.TOTAL_SQUARES) {
                val piece = board.squares[idx] ?: continue
                val col = idx % 9
                val row = idx / 9
                val sign = if (piece.color == PieceColor.RED) 1 else -1
                var pieceScore = baseValue(piece.type)
                if (piece.type == PieceType.PAWN) {
                    val crossed = if (piece.color == PieceColor.RED) row <= 4 else row >= 5
                    if (crossed) {
                        pieceScore += if (profile == EvaluationProfile.MATERIAL_ONLY) 70 else 90
                    }
                }
                if (profile == EvaluationProfile.MATERIAL_AND_PST) {
                    pieceScore += pstBonus(piece, col, row)
                }
                score += sign * pieceScore
            }
            return score
        }

        var mgScore = 0
        var egScore = 0
        var phase = 0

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

        var redPalaceAttackers = 0
        var blackPalaceAttackers = 0
        var redCannonsOnEnemyGenLine = 0
        var blackCannonsOnEnemyGenLine = 0

        val redGenIdx = board.generalIndex(PieceColor.RED)
        val blackGenIdx = board.generalIndex(PieceColor.BLACK)
        val redGenCol = if (redGenIdx >= 0) redGenIdx % 9 else 4
        val redGenRow = if (redGenIdx >= 0) redGenIdx / 9 else 9
        val blackGenCol = if (blackGenIdx >= 0) blackGenIdx % 9 else 4
        val blackGenRow = if (blackGenIdx >= 0) blackGenIdx / 9 else 0

        for (idx in 0 until BoardPos.TOTAL_SQUARES) {
            val piece = board.squares[idx] ?: continue
            val col = idx % 9
            val row = idx / 9
            val isRed = piece.color == PieceColor.RED
            val sign = if (isRed) 1 else -1
            val pst = pstBonus(piece, col, row)

            var mg = midgameValue(piece.type) + pst
            var eg = endgameValue(piece.type) + pst

            val enemyGenCol = if (isRed) blackGenCol else redGenCol
            val enemyGenRow = if (isRed) blackGenRow else redGenRow
            val distToEnemyGen = abs(col - enemyGenCol) + abs(row - enemyGenRow)

            when (piece.type) {
                PieceType.CHARIOT -> {
                    phase += 4
                    if (isRed) redChariots++ else blackChariots++
                    val mob = chariotMobilityBonus(board, col, row)
                    mg += mob
                    eg += (mob * 5) / 4
                    if (col == 3 || col == 5) {
                        mg += 14
                        eg += 12
                    }
                    val onEnemySide = if (isRed) row <= 4 else row >= 5
                    if (onEnemySide) {
                        mg += 14
                        eg += 18
                    }
                    if (distToEnemyGen <= 3 || (col in 2..6 && if (isRed) row <= 2 else row >= 7)) {
                        mg += 26
                        eg += 20
                        if (isRed) redPalaceAttackers++ else blackPalaceAttackers++
                    }
                    if (isHangingMajorPiece(board, piece, col, row)) {
                        mg -= 55
                        eg -= 65
                    }
                }

                PieceType.HORSE -> {
                    phase += 2
                    if (isRed) redHorses++ else blackHorses++
                    val packed = horseMobilityAndBlockedLegs(board, piece.color, col, row)
                    val horseMob = packed shr 8
                    val blockedLegs = packed and 0xFF
                    mg += horseMob * 4
                    eg += horseMob * 5
                    if (blockedLegs >= 3 || horseMob <= 1) {
                        mg -= 36
                        eg -= 42
                    } else {
                        mg -= blockedLegs * 9
                        eg -= blockedLegs * 11
                    }
                    val nearPalace = col in 2..6 && if (isRed) row in 1..3 else row in 6..8
                    if (nearPalace) {
                        mg += 28
                        eg += 34
                        if (isRed) redPalaceAttackers++ else blackPalaceAttackers++
                    }
                    if (isHangingMajorPiece(board, piece, col, row)) {
                        mg -= 42
                        eg -= 48
                    }
                }

                PieceType.CANNON -> {
                    phase += 2
                    if (isRed) redCannons++ else blackCannons++
                    val packed = cannonTacticalBonus(board, col, row, enemyGenCol, enemyGenRow)
                    val mountBonus = packed shr 1
                    val threatens = (packed and 1) != 0
                    mg += mountBonus
                    eg += (mountBonus * 3) / 4
                    val onEnemyBackRank = if (isRed) row == 0 else row == 9
                    if (onEnemyBackRank) {
                        mg += 22
                        eg += 14
                    }
                    if (threatens) {
                        if (isRed) {
                            redCannonsOnEnemyGenLine++
                            redPalaceAttackers++
                        } else {
                            blackCannonsOnEnemyGenLine++
                            blackPalaceAttackers++
                        }
                    }
                    if (isHangingMajorPiece(board, piece, col, row)) {
                        mg -= 42
                        eg -= 46
                    }
                }

                PieceType.PAWN -> {
                    val crossed = if (isRed) row <= 4 else row >= 5
                    val onEnemyBackRank = if (isRed) row == 0 else row == 9
                    if (crossed) {
                        if (onEnemyBackRank) {
                            mg += 55
                            eg += if (col in 3..5) 115 else 80
                        } else {
                            mg += 92
                            eg += 165
                        }
                        if (col in 3..5 && ((isRed && row in 1..3) || (!isRed && row in 6..8))) {
                            mg += 26
                            eg += 46
                            if (isRed) redPalaceAttackers++ else blackPalaceAttackers++
                        }
                        if (col > 0) {
                            val left = board.squares[row * 9 + (col - 1)]
                            if (left != null && left.color == piece.color && left.type == PieceType.PAWN) {
                                mg += 16
                                eg += 28
                            }
                        }
                        if (col < 8) {
                            val right = board.squares[row * 9 + (col + 1)]
                            if (right != null && right.color == piece.color && right.type == PieceType.PAWN) {
                                mg += 16
                                eg += 28
                            }
                        }
                    }
                }

                PieceType.ADVISOR -> if (isRed) redAdvisors++ else blackAdvisors++
                PieceType.ELEPHANT -> if (isRed) redElephants++ else blackElephants++
                PieceType.GENERAL -> {
                    val offBackRank = if (isRed) row < 9 else row > 0
                    if (offBackRank) mg -= 18
                }
            }

            mgScore += sign * mg
            egScore += sign * eg
        }

        val blackAttackPower = blackChariots * 3 + blackCannons * 2 + blackHorses * 2
        val redAttackPower = redChariots * 3 + redCannons * 2 + redHorses * 2

        if (redAdvisors == 2 && redElephants == 2) {
            mgScore += 34; egScore += 22
        } else {
            if (redAdvisors == 0 && blackAttackPower >= 3) { mgScore -= 56; egScore -= 42 }
            else if (redAdvisors == 1 && blackAttackPower >= 4) mgScore -= 18
            if (redElephants == 0 && blackAttackPower >= 3) { mgScore -= 34; egScore -= 24 }
        }
        if (blackAdvisors == 2 && blackElephants == 2) {
            mgScore -= 34; egScore -= 22
        } else {
            if (blackAdvisors == 0 && redAttackPower >= 3) { mgScore += 56; egScore += 42 }
            else if (blackAdvisors == 1 && redAttackPower >= 4) mgScore += 18
            if (blackElephants == 0 && redAttackPower >= 3) { mgScore += 34; egScore += 24 }
        }

        if (redCannonsOnEnemyGenLine >= 2) { mgScore += 48; egScore += 32 }
        if (blackCannonsOnEnemyGenLine >= 2) { mgScore -= 48; egScore -= 32 }

        if (redPalaceAttackers >= 3) { mgScore += 58; egScore += 38 }
        else if (redPalaceAttackers == 2) { mgScore += 24; egScore += 16 }
        if (blackPalaceAttackers >= 3) { mgScore -= 58; egScore -= 38 }
        else if (blackPalaceAttackers == 2) { mgScore -= 24; egScore -= 16 }

        if (redHorses >= 1 && redCannons >= 1) egScore += 28
        if (blackHorses >= 1 && blackCannons >= 1) egScore -= 28

        val clampedPhase = min(24, phase)
        return (mgScore * clampedPhase + egScore * (24 - clampedPhase)) / 24
    }

    fun evaluate(board: XiangqiBoard, profile: EvaluationProfile): Int {
        val redScore = evaluateRedPerspective(board, profile)
        return if (board.sideToMove == PieceColor.RED) redScore else -redScore
    }

    fun displayScoreForRed(board: XiangqiBoard): Double {
        val cp = evaluateRedPerspective(board, EvaluationProfile.FULL_TACTICAL)
        return (cp / 150.0).coerceIn(-15.0, 15.0)
    }

    private fun chariotMobilityBonus(board: XiangqiBoard, col: Int, row: Int): Int {
        var open = 0
        var r = row - 1
        while (r >= 0) { if (board.squares[r * 9 + col] != null) break; open++; r-- }
        r = row + 1
        while (r < 10) { if (board.squares[r * 9 + col] != null) break; open++; r++ }
        var c = col - 1
        while (c >= 0) { if (board.squares[row * 9 + c] != null) break; open++; c-- }
        c = col + 1
        while (c < 9) { if (board.squares[row * 9 + c] != null) break; open++; c++ }
        return min(open * 3, 42)
    }

    private fun horseMobilityAndBlockedLegs(
        board: XiangqiBoard,
        color: PieceColor,
        col: Int,
        row: Int
    ): Int {
        var mobility = 0
        var blocked = 0

        fun checkLeg(dc: Int, dr: Int, tc1: Int, tr1: Int, tc2: Int, tr2: Int) {
            val lc = col + dc
            val lr = row + dr
            if (lc !in 0..8 || lr !in 0..9) return
            if (board.squares[lr * 9 + lc] != null) {
                blocked++
                return
            }
            val c1 = col + tc1; val r1 = row + tr1
            if (c1 in 0..8 && r1 in 0..9) {
                val occ = board.squares[r1 * 9 + c1]
                if (occ == null || occ.color != color) mobility++
            }
            val c2 = col + tc2; val r2 = row + tr2
            if (c2 in 0..8 && r2 in 0..9) {
                val occ = board.squares[r2 * 9 + c2]
                if (occ == null || occ.color != color) mobility++
            }
        }

        checkLeg(0, -1, -1, -2, 1, -2)
        checkLeg(0, 1, -1, 2, 1, 2)
        checkLeg(-1, 0, -2, -1, -2, 1)
        checkLeg(1, 0, 2, -1, 2, 1)
        return (mobility shl 8) or blocked
    }

    private fun cannonTacticalBonus(
        board: XiangqiBoard,
        col: Int,
        row: Int,
        enemyGenCol: Int,
        enemyGenRow: Int
    ): Int {
        var bonus = 0
        var threatens = 0
        if (col == enemyGenCol) {
            val minR = min(row, enemyGenRow)
            val maxR = max(row, enemyGenRow)
            var between = 0
            for (r in (minR + 1) until maxR) {
                if (board.squares[r * 9 + col] != null) between++
            }
            when (between) {
                0 -> { bonus += 42; threatens = 1 }
                1 -> { bonus += 38; threatens = 1 }
                2 -> { bonus += 18; threatens = 1 }
            }
        }
        if (row == enemyGenRow) {
            val minC = min(col, enemyGenCol)
            val maxC = max(col, enemyGenCol)
            var between = 0
            for (c in (minC + 1) until maxC) {
                if (board.squares[row * 9 + c] != null) between++
            }
            when (between) {
                0 -> { bonus += 22; threatens = 1 }
                1 -> { bonus += 28; threatens = 1 }
            }
        }
        return (bonus shl 1) or threatens
    }

    private fun isHangingMajorPiece(
        board: XiangqiBoard,
        piece: Piece,
        col: Int,
        row: Int
    ): Boolean {
        val enemy = piece.color.opposite
        if (!isSquareAttackedQuick(board, col, row, enemy)) return false
        return !isSquareAttackedQuick(board, col, row, piece.color)
    }

    private fun isSquareAttackedQuick(
        board: XiangqiBoard,
        col: Int,
        row: Int,
        attacker: PieceColor
    ): Boolean {
        // 1. 直线（车/炮）
        val dirs = arrayOf(0 to -1, 0 to 1, -1 to 0, 1 to 0)
        for ((dc, dr) in dirs) {
            var c = col + dc
            var r = row + dr
            var jumped = false
            while (c in 0..8 && r in 0..9) {
                val p = board.squares[r * 9 + c]
                if (p != null) {
                    if (!jumped) {
                        if (p.color == attacker && p.type == PieceType.CHARIOT) return true
                        jumped = true
                    } else {
                        if (p.color == attacker && p.type == PieceType.CANNON) return true
                        break
                    }
                }
                c += dc
                r += dr
            }
        }

        // 2. 马攻击（反向检测马腿）
        val knightChecks = arrayOf(
            intArrayOf(-1, -2, -1, -1), intArrayOf(1, -2, 1, -1),
            intArrayOf(-1,  2, -1,  1), intArrayOf(1,  2, 1,  1),
            intArrayOf(-2, -1, -1, -1), intArrayOf(-2, 1, -1, 1),
            intArrayOf(2,  -1,  1, -1), intArrayOf(2,  1,  1, 1)
        )
        for (k in knightChecks) {
            val kc = col + k[0]
            val kr = row + k[1]
            if (kc in 0..8 && kr in 0..9) {
                val p = board.squares[kr * 9 + kc]
                if (p != null && p.color == attacker && p.type == PieceType.HORSE) {
                    if (board.squares[(row + k[3]) * 9 + (col + k[2])] == null) return true
                }
            }
        }

        // 3. 兵/卒攻击
        val pawnSrcRow = if (attacker == PieceColor.RED) row + 1 else row - 1
        if (pawnSrcRow in 0..9) {
            val p = board.squares[pawnSrcRow * 9 + col]
            if (p != null && p.color == attacker && p.type == PieceType.PAWN) return true
        }
        val onEnemySide = if (attacker == PieceColor.RED) row <= 4 else row >= 5
        if (onEnemySide) {
            if (col > 0) {
                val p = board.squares[row * 9 + (col - 1)]
                if (p != null && p.color == attacker && p.type == PieceType.PAWN) return true
            }
            if (col < 8) {
                val p = board.squares[row * 9 + (col + 1)]
                if (p != null && p.color == attacker && p.type == PieceType.PAWN) return true
            }
        }
        return false
    }
}
