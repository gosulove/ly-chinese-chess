package com.leongyutrading.lychinesechess.core.engine

import com.leongyutrading.lychinesechess.core.model.BoardPos
import com.leongyutrading.lychinesechess.core.model.Piece

object ZobristHash {
    val pieceSquareKeys: Array<LongArray>
    val blackToMoveKey: Long

    init {
        var state = 0x5849414E47514921L
        fun nextRandom(): Long {
            state += -7046029254386353131L // 0x9E3779B97F4A7C15
            var z = state
            z = (z xor (z ushr 30)) * -4658895280553007687L
            z = (z xor (z ushr 27)) * -7723592293110705685L
            return z xor (z ushr 31)
        }

        pieceSquareKeys = Array(14) {
            LongArray(BoardPos.TOTAL_SQUARES) { nextRandom() }
        }
        blackToMoveKey = nextRandom()
    }

    fun key(piece: Piece, squareIndex: Int): Long =
        pieceSquareKeys[piece.zobristPieceIndex][squareIndex]
}
