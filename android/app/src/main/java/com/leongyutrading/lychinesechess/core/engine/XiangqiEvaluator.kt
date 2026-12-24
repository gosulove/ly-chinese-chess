package com.leongyutrading.lychinesechess.core.engine

import com.leongyutrading.lychinesechess.core.model.BoardPos
import com.leongyutrading.lychinesechess.core.model.Piece
import com.leongyutrading.lychinesechess.core.model.PieceColor
import com.leongyutrading.lychinesechess.core.model.PieceType
import kotlin.math.max
import kotlin.math.min

enum class EvaluationProfile {
    MATERIAL_ONLY,
    MATERIAL_AND_PST,
    FULL_TACTICAL
}

object XiangqiEvaluator {
    fun baseValue(type: PieceType): Int = when (type) {
        PieceType.GENERAL -> 10_000
        PieceType.CHARIOT -> 900
        PieceType.CANNON -> 450
        PieceType.HORSE -> 400
        PieceType.ELEPHANT -> 200
        PieceType.ADVISOR -> 200
        PieceType.PAWN -> 100
    }

    private val chariotPST = intArrayOf(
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
    )

    private val horsePST = intArrayOf(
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
    )

    private val cannonPST = intArrayOf(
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
    )

    private val pawnPST = intArrayOf(
         0,  3,  6,  9,  12,  9,  6,  3,  0,
        18, 36, 56, 80, 120, 80, 56, 36, 18,
        14, 26, 42, 60,  80, 60, 42, 26, 14,
        10, 20, 30, 34,  40, 34, 30, 20, 10,
         6, 12, 18, 18,  20, 18, 18, 12,  6,
         2,  0,  8,  0,   8,  0,  8,  0,  2,
         0,  0, -2,  0,   4,  0, -2,  0,  0,
         0,  0,  0,  0,   0,  0,  0,  0,  0,
         0,  0,  0,  0,   0,  0,  0,  0,  0,
         0,  0,  0,  0,   0,  0,  0,  0,  0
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
        0, 0, 0,  0, 24,  0, 0, 0, 0,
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
        16, 0,  0, 0, 24, 0,  0, 0, 16,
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
        0, 0, 0, -4, -2, -4, 0, 0, 0,
        0, 0, 0,  2,  4,  2, 0, 0, 0,
        0, 0, 0,  6, 12,  6, 0, 0, 0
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
        var score = 0
        var redAdvisors = 0
        var blackAdvisors = 0
        var redElephants = 0
        var blackElephants = 0
        var totalPieces = 0

        for (idx in 0 until BoardPos.TOTAL_SQUARES) {
            val piece = board.squares[idx] ?: continue
            totalPieces++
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

            if (profile != EvaluationProfile.MATERIAL_ONLY) {
                pieceScore += pstBonus(piece, col, row)
            }

            if (profile == EvaluationProfile.FULL_TACTICAL) {
                when (piece.type) {
                    PieceType.ADVISOR -> if (piece.color == PieceColor.RED) redAdvisors++ else blackAdvisors++
                    PieceType.ELEPHANT -> if (piece.color == PieceColor.RED) redElephants++ else blackElephants++
                    PieceType.CHARIOT -> pieceScore += chariotMobilityBonus(board, col, row)
                    PieceType.CANNON -> pieceScore += cannonMountBonus(board, piece.color, col, row)
                    PieceType.PAWN -> pieceScore += advancedPawnBonus(board, piece.color, col, row)
                    else -> {}
                }
            }

            score += sign * pieceScore
        }

        if (profile == EvaluationProfile.FULL_TACTICAL) {
            if (redAdvisors == 2 && redElephants == 2) score += 28 else if (redAdvisors == 0) score -= 32
            if (blackAdvisors == 2 && blackElephants == 2) score -= 28 else if (blackAdvisors == 0) score += 32

            if (totalPieces <= 16) {
                for (p in board.squares) {
                    if (p == null) continue
                    val sign = if (p.color == PieceColor.RED) 1 else -1
                    if (p.type == PieceType.HORSE) score += sign * 24
                    else if (p.type == PieceType.CANNON) score -= sign * 18
                }
            }
        }
        return score
    }

    fun evaluate(board: XiangqiBoard, profile: EvaluationProfile): Int {
        val redScore = evaluateRedPerspective(board, profile)
        return if (board.sideToMove == PieceColor.RED) redScore else -redScore
    }

    fun displayScoreForRed(board: XiangqiBoard): Double {
        val cp = evaluateRedPerspective(board, EvaluationProfile.FULL_TACTICAL)
        return (cp.toDouble() / 150.0).coerceIn(-15.0, 15.0)
    }

    private fun chariotMobilityBonus(board: XiangqiBoard, col: Int, row: Int): Int {
        var open = 0
        var r = row - 1
        while (r >= 0 && board.squares[r * 9 + col] == null) { open++; r-- }
        r = row + 1
        while (r < 10 && board.squares[r * 9 + col] == null) { open++; r++ }
        var c = col - 1
        while (c >= 0 && board.squares[row * 9 + c] == null) { open++; c-- }
        c = col + 1
        while (c < 9 && board.squares[row * 9 + c] == null) { open++; c++ }
        return min(open * 3, 36)
    }

    private fun cannonMountBonus(board: XiangqiBoard, color: PieceColor, col: Int, row: Int): Int {
        val egIdx = board.generalIndex(color.opposite)
        if (egIdx < 0) return 0
        val egc = egIdx % 9
        val egr = egIdx / 9
        var bonus = 0
        if (col == egc) {
            var between = 0
            for (r in (min(row, egr) + 1) until max(row, egr)) {
                if (board.squares[r * 9 + col] != null) between++
            }
            if (between == 1) bonus += 32 else if (between == 2) bonus += 14
        }
        if (row == egr) {
            var between = 0
            for (c in (min(col, egc) + 1) until max(col, egc)) {
                if (board.squares[row * 9 + c] != null) between++
            }
            if (between == 1) bonus += 20
        }
        return bonus
    }

    private fun advancedPawnBonus(board: XiangqiBoard, color: PieceColor, col: Int, row: Int): Int {
        val crossed = if (color == PieceColor.RED) row <= 4 else row >= 5
        if (!crossed) return 0
        var bonus = 0
        if (col in 3..5) {
            if ((color == PieceColor.RED && row in 1..3) || (color == PieceColor.BLACK && row in 6..8)) {
                bonus += 24
            }
        }
        if (col > 0) {
            val left = board.squares[row * 9 + (col - 1)]
            if (left != null && left.color == color && left.type == PieceType.PAWN) bonus += 14
        }
        if (col < 8) {
            val right = board.squares[row * 9 + (col + 1)]
            if (right != null && right.color == color && right.type == PieceType.PAWN) bonus += 14
        }
        return bonus
    }
}
