package com.leongyutrading.lychinesechess.core.engine

import com.leongyutrading.lychinesechess.core.model.BoardPos
import com.leongyutrading.lychinesechess.core.model.ChessMove
import kotlin.random.Random

/**
 * 中国象棋主流开局库（29 套经典定式 × 自动左右镜像 = 58 套开局变例，与 iOS 端完全一致）
 * 涵盖中炮对屏风马、五七/五八/五六炮、中炮对反宫马、顺手炮、列手炮、仙人指路、飞相局、起马局、过宫炮、仕角炮
 */
object OpeningBook {
    private data class WeightedMove(val ucci: String, val weight: Int)

    private val entries: Map<String, List<WeightedMove>>
    val variationCount: Int

    init {
        val lines = listOf(
            // 1. 中炮对屏风马（8 套）
            listOf("h2e2", "h9g7", "h0g2", "i9h9", "i0h0", "b9c7", "c3c4", "c6c5", "h0h6", "h7i7", "b0c2", "a9b9") to 10,
            listOf("h2e2", "h9g7", "h0g2", "c6c5", "i0h0", "b9c7", "c3c4", "h7i7", "b0c2", "i9h9", "a0b0", "c9e7") to 10,
            listOf("h2e2", "h9g7", "h0g2", "i9h9", "i0h0", "b9c7", "g3g4", "g6g5", "b0c2", "h7i7", "a0b0", "a9b9") to 9,
            listOf("h2e2", "h9g7", "h0g2", "i9h9", "i0h0", "b9c7", "h0h6", "g6g5", "e3e4", "c9e7", "b0c2", "d9e8") to 8,
            listOf("h2e2", "h9g7", "h0g2", "c6c5", "i0h0", "b9c7", "g3g4", "i9h9", "b2c2", "h7i7", "b0a2", "c9e7") to 9,
            listOf("h2e2", "h9g7", "h0g2", "i9h9", "i0h0", "b9c7", "b0c2", "c6c5", "b2b4", "h7i7", "c3c4", "c9e7") to 8,
            listOf("h2e2", "h9g7", "h0g2", "i9h9", "i0h0", "b9c7", "c3c4", "c6c5", "b0c2", "c9e7", "b2d2", "d9e8") to 9,
            listOf("h2e2", "h9g7", "h0g2", "i9h9", "i0h0", "b9c7", "b0c2", "c6c5", "b2b4", "d9e8", "c3c4", "c9e7") to 7,

            // 2. 中炮对反宫马（4 套）
            listOf("h2e2", "b9c7", "h0g2", "h7f7", "i0h0", "h9g7", "c3c4", "i9h9", "b0c2", "c6c5", "a0b0", "c9e7") to 9,
            listOf("h2e2", "b9c7", "h0g2", "h7f7", "i0h0", "h9g7", "g3g4", "c6c5", "b0c2", "i9h9", "b2d2", "d9e8") to 8,
            listOf("h2e2", "b9c7", "h0g2", "h7f7", "i0h0", "h9g7", "e3e4", "c9e7", "b0c2", "i9h9", "h0h6", "d9e8") to 7,
            listOf("h2e2", "b9c7", "h0g2", "h7f7", "i0h0", "h9g7", "b0c2", "i9h9", "b2d2", "c6c5", "a0b0", "d9e8") to 8,

            // 3. 顺手炮（4 套）
            listOf("h2e2", "h7e7", "h0g2", "h9g7", "i0h0", "i9i8", "b0c2", "i8d8", "a0b0", "b9c7", "g3g4", "d8d4") to 8,
            listOf("h2e2", "h7e7", "h0g2", "h9g7", "i0h0", "b9c7", "h0h6", "i9h9", "b0c2", "c6c5", "c3c4", "a9b9") to 7,
            listOf("h2e2", "h7e7", "h0g2", "h9g7", "i0i1", "i9h9", "i1d1", "b9c7", "b0c2", "h9h5", "g3g4", "d9e8") to 7,
            listOf("h2e2", "h7e7", "h0g2", "h9g7", "i0h0", "i9h9", "c3c4", "c6c5", "g3g4", "b9c7", "b0c2", "a9b9") to 7,

            // 4. 列手炮（2 套）
            listOf("h2e2", "b7e7", "h0g2", "b9c7", "i0h0", "a9b9", "b0c2", "h9g7", "c3c4", "c6c5", "a0b0", "d9e8") to 6,
            listOf("h2e2", "b7e7", "h0g2", "h9g7", "i0h0", "b9c7", "b0c2", "a9b9", "g3g4", "g6g5", "b2d2", "d9e8") to 6,

            // 5. 仙人指路（4 套）
            listOf("c3c4", "b7c7", "h2e2", "h9g7", "h0g2", "i9h9", "i0h0", "c9e7", "b0c2", "b9a7", "a0b0", "d9e8") to 9,
            listOf("c3c4", "c6c5", "b2e2", "h9g7", "b0c2", "i9h9", "a0b0", "b9c7", "h0g2", "g6g5", "i0h0", "c9e7") to 9,
            listOf("c3c4", "c9e7", "h2e2", "h9g7", "h0g2", "i9h9", "i0h0", "b9c7", "b0c2", "c6c5", "a0b0", "d9e8") to 8,
            listOf("c3c4", "h9g7", "b2e2", "b9c7", "b0c2", "i9h9", "h0g2", "c6c5", "i0h0", "c9e7", "a0b0", "d9e8") to 8,

            // 6. 飞相局（4 套）
            listOf("g0e2", "h7d7", "h0g2", "h9g7", "i0h0", "i9h9", "c3c4", "c6c5", "b0c2", "b9c7", "a0b0", "c9e7") to 8,
            listOf("g0e2", "b7e7", "h0g2", "b9c7", "b0c2", "a9b9", "i0h0", "h9g7", "c3c4", "c6c5", "b2d2", "d9e8") to 8,
            listOf("g0e2", "h7e7", "b0c2", "h9g7", "a0b0", "i9h9", "h0g2", "b9c7", "g3g4", "g6g5", "i0h0", "d9e8") to 7,
            listOf("g0e2", "c6c5", "b0c2", "b9c7", "a0b0", "h9g7", "h0g2", "i9h9", "c3c4", "c9e7", "i0h0", "d9e8") to 7,

            // 7. 起马局 / 过宫炮 / 仕角炮（3 套）
            listOf("h0g2", "c6c5", "h2e2", "h9g7", "i0h0", "i9h9", "b0c2", "b9c7", "c3c4", "c9e7", "a0b0", "d9e8") to 7,
            listOf("h2d2", "h9g7", "h0g2", "i9h9", "i0h0", "c6c5", "c3c4", "b9c7", "b0c2", "c9e7", "a0b0", "d9e8") to 7,
            listOf("b2d2", "h7e7", "b0c2", "h9g7", "a0b0", "i9h9", "h0g2", "b9c7", "c3c4", "c6c5", "i0h0", "c9e7") to 6
        )

        variationCount = lines.size * 2
        val map = HashMap<String, HashMap<String, Int>>()

        fun insertLine(line: List<String>, weight: Int) {
            val board = XiangqiBoard()
            for (ucci in line) {
                val parsed = ChessMove.fromUcci(ucci) ?: break
                val legal = XiangqiRules.validateMove(parsed.from, parsed.to, board) ?: break
                val key = board.positionKey
                val bucket = map.getOrPut(key) { HashMap() }
                bucket[legal.ucciNotation] = (bucket[legal.ucciNotation] ?: 0) + weight
                board.makeMove(legal)
            }
        }

        fun mirrorUcci(ucci: String): String {
            val move = ChessMove.fromUcci(ucci) ?: return ucci
            val mf = BoardPos(move.from.row, 8 - move.from.col)
            val mt = BoardPos(move.to.row, 8 - move.to.col)
            return ChessMove(mf, mt).ucciNotation
        }

        for ((line, weight) in lines) {
            insertLine(line, weight)
            insertLine(line.map(::mirrorUcci), weight)
        }

        entries = map.mapValues { (_, weights) ->
            weights.map { (k, v) -> WeightedMove(k, v) }.sortedByDescending { it.weight }
        }
    }

    val positionCount: Int get() = entries.size

    fun lookup(board: XiangqiBoard, maxPly: Int, preferTop: Boolean = false): ChessMove? {
        if (board.plyCount >= maxPly) return null
        val candidates = entries[board.positionKey] ?: return null
        val valid = candidates.mapNotNull { item ->
            val parsed = ChessMove.fromUcci(item.ucci) ?: return@mapNotNull null
            val legal = XiangqiRules.validateMove(parsed.from, parsed.to, board) ?: return@mapNotNull null
            legal to item.weight
        }
        if (valid.isEmpty()) return null

        if (preferTop) {
            val topWeight = valid[0].second
            val topTier = valid.filter { it.second >= ((topWeight * 7) / 10).coerceAtLeast(1) }
            return topTier.random().first
        }

        val total = valid.sumOf { it.second }.coerceAtLeast(1)
        var roll = Random.nextInt(total)
        for ((move, weight) in valid) {
            roll -= weight
            if (roll < 0) return move
        }
        return valid[0].first
    }
}
