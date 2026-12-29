package com.leongyutrading.lychinesechess.core.engine

import com.leongyutrading.lychinesechess.core.model.BoardPos
import com.leongyutrading.lychinesechess.core.model.ChessMove
import com.leongyutrading.lychinesechess.core.model.Piece
import com.leongyutrading.lychinesechess.core.model.PieceColor
import com.leongyutrading.lychinesechess.core.model.PieceType

data class MoveUndoRecord(
    val move: ChessMove,
    val movedPiece: Piece,
    val capturedPiece: Piece?,
    val previousHalfMoveClock: Int,
    val previousZobristHash: Long,
    val previousRedGeneralIndex: Int,
    val previousBlackGeneralIndex: Int
)

class XiangqiBoard private constructor(
    val squares: Array<Piece?>,
    var sideToMove: PieceColor,
    var halfMoveClock: Int,
    var fullMoveNumber: Int,
    var zobristHash: Long,
    var redGeneralIndex: Int,
    var blackGeneralIndex: Int,
    val history: MutableList<MoveUndoRecord>,
    val positionHashHistory: MutableList<Long>,
    val checkHistory: MutableList<Boolean>
) {
    constructor() : this(
        squares = arrayOfNulls(BoardPos.TOTAL_SQUARES),
        sideToMove = PieceColor.RED,
        halfMoveClock = 0,
        fullMoveNumber = 1,
        zobristHash = 0L,
        redGeneralIndex = -1,
        blackGeneralIndex = -1,
        history = mutableListOf(),
        positionHashHistory = mutableListOf(),
        checkHistory = mutableListOf()
    ) {
        load(INITIAL_FEN)
    }

    fun copy(): XiangqiBoard = XiangqiBoard(
        squares = squares.copyOf(),
        sideToMove = sideToMove,
        halfMoveClock = halfMoveClock,
        fullMoveNumber = fullMoveNumber,
        zobristHash = zobristHash,
        redGeneralIndex = redGeneralIndex,
        blackGeneralIndex = blackGeneralIndex,
        history = history.toMutableList(),
        positionHashHistory = positionHashHistory.toMutableList(),
        checkHistory = checkHistory.toMutableList()
    )

    fun load(fen: String): Boolean {
        val parts = fen.trim().split(" ")
        if (parts.isEmpty()) return false
        val ranks = parts[0].split("/")
        if (ranks.size != BoardPos.ROWS) return false

        val newSquares = arrayOfNulls<Piece>(BoardPos.TOTAL_SQUARES)
        var newRedGen = -1
        var newBlackGen = -1

        for ((rankIdx, rankStr) in ranks.withIndex()) {
            var fileIdx = 0
            for (ch in rankStr) {
                val digit = ch.digitToIntOrNull()
                if (digit != null) {
                    fileIdx += digit
                } else {
                    val piece = PieceType.fromFenChar(ch) ?: return false
                    if (fileIdx >= BoardPos.COLS) return false
                    val sq = rankIdx * BoardPos.COLS + fileIdx
                    newSquares[sq] = piece
                    if (piece.type == PieceType.GENERAL) {
                        if (piece.color == PieceColor.RED) newRedGen = sq else newBlackGen = sq
                    }
                    fileIdx++
                }
            }
            if (fileIdx != BoardPos.COLS) return false
        }

        newSquares.copyInto(squares)
        redGeneralIndex = newRedGen
        blackGeneralIndex = newBlackGen
        sideToMove = if (parts.size >= 2 && parts[1].equals("b", ignoreCase = true)) {
            PieceColor.BLACK
        } else {
            PieceColor.RED
        }
        halfMoveClock = parts.getOrNull(4)?.toIntOrNull() ?: 0
        fullMoveNumber = (parts.getOrNull(5)?.toIntOrNull() ?: 1).coerceAtLeast(1)
        history.clear()
        zobristHash = computeFullHash()
        positionHashHistory.clear()
        positionHashHistory.add(zobristHash)
        checkHistory.clear()
        checkHistory.add(XiangqiRules.isInCheck(this, sideToMove))
        return true
    }

    fun toFen(includeCounters: Boolean = true): String {
        val sb = StringBuilder(96)
        for (row in 0 until BoardPos.ROWS) {
            if (row > 0) sb.append('/')
            var emptyRun = 0
            for (col in 0 until BoardPos.COLS) {
                val piece = squares[row * BoardPos.COLS + col]
                if (piece != null) {
                    if (emptyRun > 0) {
                        sb.append(emptyRun)
                        emptyRun = 0
                    }
                    sb.append(piece.fenChar)
                } else {
                    emptyRun++
                }
            }
            if (emptyRun > 0) sb.append(emptyRun)
        }
        val sideChar = if (sideToMove == PieceColor.RED) "w" else "b"
        return if (includeCounters) {
            "$sb $sideChar - - $halfMoveClock $fullMoveNumber"
        } else {
            "$sb $sideChar"
        }
    }

    val positionKey: String get() = toFen(includeCounters = false)

    fun pieceAt(pos: BoardPos): Piece? = if (pos.isValid) squares[pos.index] else null

    fun generalIndex(color: PieceColor): Int =
        if (color == PieceColor.RED) redGeneralIndex else blackGeneralIndex

    fun computeFullHash(): Long {
        var h = 0L
        for (idx in 0 until BoardPos.TOTAL_SQUARES) {
            val piece = squares[idx]
            if (piece != null) {
                h = h xor ZobristHash.key(piece, idx)
            }
        }
        if (sideToMove == PieceColor.BLACK) {
            h = h xor ZobristHash.blackToMoveKey
        }
        return h
    }

    fun makeMove(move: ChessMove) {
        val fromIdx = move.from.index
        val toIdx = move.to.index
        val movingPiece = squares[fromIdx] ?: return
        val captured = squares[toIdx]

        history.add(
            MoveUndoRecord(
                move = ChessMove(move.from, move.to, captured),
                movedPiece = movingPiece,
                capturedPiece = captured,
                previousHalfMoveClock = halfMoveClock,
                previousZobristHash = zobristHash,
                previousRedGeneralIndex = redGeneralIndex,
                previousBlackGeneralIndex = blackGeneralIndex
            )
        )

        zobristHash = zobristHash xor ZobristHash.key(movingPiece, fromIdx)
        if (captured != null) {
            zobristHash = zobristHash xor ZobristHash.key(captured, toIdx)
        }
        zobristHash = zobristHash xor ZobristHash.key(movingPiece, toIdx)
        zobristHash = zobristHash xor ZobristHash.blackToMoveKey

        squares[fromIdx] = null
        squares[toIdx] = movingPiece

        if (movingPiece.type == PieceType.GENERAL) {
            if (movingPiece.color == PieceColor.RED) redGeneralIndex = toIdx else blackGeneralIndex = toIdx
        }
        if (captured?.type == PieceType.GENERAL) {
            if (captured.color == PieceColor.RED) redGeneralIndex = -1 else blackGeneralIndex = -1
        }

        halfMoveClock = if (captured != null) 0 else halfMoveClock + 1
        if (sideToMove == PieceColor.BLACK) {
            fullMoveNumber++
        }
        sideToMove = sideToMove.opposite
        positionHashHistory.add(zobristHash)
        checkHistory.add(XiangqiRules.isInCheck(this, sideToMove))
    }

    fun unmakeLastMove(): MoveUndoRecord? {
        if (history.isEmpty()) return null
        val record = history.removeAt(history.lastIndex)
        if (positionHashHistory.isNotEmpty()) {
            positionHashHistory.removeAt(positionHashHistory.lastIndex)
        }
        if (checkHistory.isNotEmpty()) {
            checkHistory.removeAt(checkHistory.lastIndex)
        }

        squares[record.move.from.index] = record.movedPiece
        squares[record.move.to.index] = record.capturedPiece

        halfMoveClock = record.previousHalfMoveClock
        zobristHash = record.previousZobristHash
        redGeneralIndex = record.previousRedGeneralIndex
        blackGeneralIndex = record.previousBlackGeneralIndex

        sideToMove = sideToMove.opposite
        if (sideToMove == PieceColor.BLACK) {
            fullMoveNumber = (fullMoveNumber - 1).coerceAtLeast(1)
        }
        return record
    }

    fun currentPositionRepetitionCount(): Int {
        var count = 0
        for (h in positionHashHistory) {
            if (h == zobristHash) count++
        }
        return count
    }

    val totalPieceCount: Int
        get() = squares.count { it != null }

    /** 有效进攻子力数（车、马、炮及已过河的兵/卒；未过河兵/卒与将帅士象不计入） */
    val attackingPieceCount: Int
        get() {
            var count = 0
            for (idx in 0 until BoardPos.TOTAL_SQUARES) {
                val p = squares[idx] ?: continue
                when (p.type) {
                    PieceType.CHARIOT, PieceType.HORSE, PieceType.CANNON -> count++
                    PieceType.PAWN -> if (BoardPos.fromIndex(idx).hasCrossedRiver(p.color)) count++
                    PieceType.GENERAL, PieceType.ADVISOR, PieceType.ELEPHANT -> Unit
                }
            }
            return count
        }

    /** 执行空着（供 Null Move Pruning 搜索使用，仅切换行棋方与 Zobrist 哈希） */
    fun makeNullMove() {
        zobristHash = zobristHash xor ZobristHash.blackToMoveKey
        sideToMove = sideToMove.opposite
        positionHashHistory.add(zobristHash)
        checkHistory.add(false)
    }

    /** 撤销空着 */
    fun unmakeNullMove() {
        if (positionHashHistory.isNotEmpty()) {
            positionHashHistory.removeAt(positionHashHistory.lastIndex)
        }
        if (checkHistory.isNotEmpty()) {
            checkHistory.removeAt(checkHistory.lastIndex)
        }
        zobristHash = zobristHash xor ZobristHash.blackToMoveKey
        sideToMove = sideToMove.opposite
    }

    /** 判断指定阵营是否仍保有车、马、炮等大子（残局缺少大子时禁用空着裁剪以防 zugzwang 误判） */
    fun hasNonPawnMajorPiece(color: PieceColor): Boolean {
        for (p in squares) {
            if (p != null && p.color == color &&
                (p.type == PieceType.CHARIOT || p.type == PieceType.HORSE || p.type == PieceType.CANNON)
            ) {
                return true
            }
        }
        return false
    }

    val lastMove: ChessMove? get() = history.lastOrNull()?.move
    val plyCount: Int get() = history.size

    companion object {
        const val INITIAL_FEN = "rnbakabnr/9/1c5c1/p1p1p1p1p/9/9/P1P1P1P1P/1C5C1/9/RNBAKABNR w - - 0 1"

        fun fromFen(fen: String): XiangqiBoard? {
            val b = XiangqiBoard()
            return if (b.load(fen)) b else null
        }
    }
}
