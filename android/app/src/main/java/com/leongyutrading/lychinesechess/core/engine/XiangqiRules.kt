package com.leongyutrading.lychinesechess.core.engine

import com.leongyutrading.lychinesechess.core.model.BoardPos
import com.leongyutrading.lychinesechess.core.model.ChessMove
import com.leongyutrading.lychinesechess.core.model.GameEndReason
import com.leongyutrading.lychinesechess.core.model.GameStatus
import com.leongyutrading.lychinesechess.core.model.Piece
import com.leongyutrading.lychinesechess.core.model.PieceColor
import com.leongyutrading.lychinesechess.core.model.PieceType
import kotlin.math.max
import kotlin.math.min

object XiangqiRules {
    private val orthogonalDirs = arrayOf(intArrayOf(1, 0), intArrayOf(-1, 0), intArrayOf(0, 1), intArrayOf(0, -1))
    private val advisorDirs = arrayOf(intArrayOf(1, 1), intArrayOf(1, -1), intArrayOf(-1, 1), intArrayOf(-1, -1))
    // (dCol, dRow, eyeCol, eyeRow)
    private val elephantSteps = arrayOf(
        intArrayOf(2, 2, 1, 1),
        intArrayOf(2, -2, 1, -1),
        intArrayOf(-2, 2, -1, 1),
        intArrayOf(-2, -2, -1, -1)
    )
    // (dCol, dRow, legCol, legRow)
    private val horseSteps = arrayOf(
        intArrayOf(2, 1, 1, 0),
        intArrayOf(2, -1, 1, 0),
        intArrayOf(-2, 1, -1, 0),
        intArrayOf(-2, -1, -1, 0),
        intArrayOf(1, 2, 0, 1),
        intArrayOf(-1, 2, 0, 1),
        intArrayOf(1, -2, 0, -1),
        intArrayOf(-1, -2, 0, -1)
    )
    private val reverseHorseChecks = arrayOf(
        intArrayOf(-2, -1, -1, -1),
        intArrayOf(-2, 1, -1, 1),
        intArrayOf(2, -1, 1, -1),
        intArrayOf(2, 1, 1, 1),
        intArrayOf(-1, -2, -1, -1),
        intArrayOf(1, -2, 1, -1),
        intArrayOf(-1, 2, -1, 1),
        intArrayOf(1, 2, 1, 1)
    )

    fun areGeneralsFacing(board: XiangqiBoard): Boolean {
        val redIdx = board.redGeneralIndex
        val blackIdx = board.blackGeneralIndex
        if (redIdx < 0 || blackIdx < 0) return false

        val redCol = redIdx % 9
        val blackCol = blackIdx % 9
        if (redCol != blackCol) return false

        val topRow = min(redIdx / 9, blackIdx / 9)
        val bottomRow = max(redIdx / 9, blackIdx / 9)
        for (r in (topRow + 1) until bottomRow) {
            if (board.squares[r * 9 + redCol] != null) return false
        }
        return true
    }

    fun isInCheck(board: XiangqiBoard, color: PieceColor): Boolean {
        val genIdx = board.generalIndex(color)
        if (genIdx < 0) return true

        val gc = genIdx % 9
        val gr = genIdx / 9
        val enemy = color.opposite

        for (dir in orthogonalDirs) {
            val dc = dir[0]
            val dr = dir[1]
            var c = gc + dc
            var r = gr + dr
            var jumpedScreen = false
            while (c in 0..8 && r in 0..9) {
                val p = board.squares[r * 9 + c]
                if (p != null) {
                    if (!jumpedScreen) {
                        if (p.color == enemy && (p.type == PieceType.CHARIOT || p.type == PieceType.GENERAL)) {
                            return true
                        }
                        jumpedScreen = true
                    } else {
                        if (p.color == enemy && p.type == PieceType.CANNON) {
                            return true
                        }
                        break
                    }
                }
                c += dc
                r += dr
            }
        }

        for (chk in reverseHorseChecks) {
            val hc = gc + chk[0]
            val hr = gr + chk[1]
            if (hc !in 0..8 || hr !in 0..9) continue
            val p = board.squares[hr * 9 + hc]
            if (p != null && p.color == enemy && p.type == PieceType.HORSE) {
                val legC = gc + chk[2]
                val legR = gr + chk[3]
                if (board.squares[legR * 9 + legC] == null) {
                    return true
                }
            }
        }

        val enemyPawnForward = if (color == PieceColor.RED) -1 else 1
        val pawnCoords = arrayOf(
            intArrayOf(gc, gr + enemyPawnForward),
            intArrayOf(gc - 1, gr),
            intArrayOf(gc + 1, gr)
        )
        for (coord in pawnCoords) {
            val pc = coord[0]
            val pr = coord[1]
            if (pc !in 0..8 || pr !in 0..9) continue
            val p = board.squares[pr * 9 + pc]
            if (p != null && p.color == enemy && p.type == PieceType.PAWN) {
                return true
            }
        }

        return false
    }

    fun generatePseudoLegalMoves(
        color: PieceColor,
        board: XiangqiBoard,
        capturesOnly: Boolean = false
    ): List<ChessMove> {
        val moves = ArrayList<ChessMove>(if (capturesOnly) 16 else 44)
        for (idx in 0 until BoardPos.TOTAL_SQUARES) {
            val piece = board.squares[idx] ?: continue
            if (piece.color != color) continue
            appendPseudoLegalMoves(piece, BoardPos.fromIndex(idx), board, capturesOnly, moves)
        }
        return moves
    }

    fun generateLegalMoves(
        color: PieceColor,
        board: XiangqiBoard,
        capturesOnly: Boolean = false
    ): List<ChessMove> {
        val pseudo = generatePseudoLegalMoves(color, board, capturesOnly)
        val scratch = board.copy()
        val legal = ArrayList<ChessMove>(pseudo.size)
        for (move in pseudo) {
            scratch.makeMove(move)
            val safe = !areGeneralsFacing(scratch) && !isInCheck(scratch, color)
            scratch.unmakeLastMove()
            if (safe) legal.add(move)
        }
        return legal
    }

    fun legalMovesFrom(pos: BoardPos, board: XiangqiBoard): List<ChessMove> {
        val piece = board.pieceAt(pos) ?: return emptyList()
        if (piece.color != board.sideToMove) return emptyList()

        val pseudo = ArrayList<ChessMove>(16)
        appendPseudoLegalMoves(piece, pos, board, false, pseudo)

        val scratch = board.copy()
        val legal = ArrayList<ChessMove>(pseudo.size)
        for (move in pseudo) {
            scratch.makeMove(move)
            val safe = !areGeneralsFacing(scratch) && !isInCheck(scratch, piece.color)
            scratch.unmakeLastMove()
            if (safe) legal.add(move)
        }
        return legal
    }

    fun validateMove(from: BoardPos, to: BoardPos, board: XiangqiBoard): ChessMove? =
        legalMovesFrom(from, board).firstOrNull { it.to == to }

    /**
     * 检测长将违规方：在重复局面循环中单方连续每步将军达到 minOccurrences 次时，禁止判和，判将军方长将违规负
     */
    fun perpetualCheckLoser(board: XiangqiBoard, minOccurrences: Int = 3): PieceColor? {
        val hashes = board.positionHashHistory
        val checks = board.checkHistory
        val n = hashes.size
        if (n < 5 || checks.size != n) return null

        val currentHash = board.zobristHash
        val matchIndices = ArrayList<Int>(4)
        for (i in 0 until n) {
            if (hashes[i] == currentHash) matchIndices.add(i)
        }
        if (matchIndices.size < minOccurrences) return null

        val lastIdx = n - 1
        val startIdx = matchIndices[matchIndices.size - minOccurrences]
        if (startIdx >= lastIdx) return null

        val lastMover = board.sideToMove.opposite
        val currentSide = board.sideToMove

        var lastMoverMoves = 0
        var lastMoverAllChecks = true
        var currentSideMoves = 0
        var currentSideAllChecks = true

        for (k in (startIdx + 1)..lastIdx) {
            if ((lastIdx - k) % 2 == 0) {
                lastMoverMoves++
                if (!checks[k]) lastMoverAllChecks = false
            } else {
                currentSideMoves++
                if (!checks[k]) currentSideAllChecks = false
            }
        }

        val lastMoverPerpetual = lastMoverMoves > 0 && lastMoverAllChecks
        val currentSidePerpetual = currentSideMoves > 0 && currentSideAllChecks

        if (lastMoverPerpetual && !currentSidePerpetual) return lastMover
        if (currentSidePerpetual && !lastMoverPerpetual) return currentSide
        return null
    }

    fun evaluateStatus(board: XiangqiBoard): GameStatus {
        val current = board.sideToMove
        val legal = generateLegalMoves(current, board)
        if (legal.isEmpty()) {
            val winner = current.opposite
            return if (isInCheck(board, current)) {
                GameStatus.Finished(winner, GameEndReason.CHECKMATE)
            } else {
                GameStatus.Finished(winner, GameEndReason.STALEMATE)
            }
        }
        if (board.currentPositionRepetitionCount() >= 3) {
            val violator = perpetualCheckLoser(board, minOccurrences = 3)
            if (violator != null) {
                return GameStatus.Finished(violator.opposite, GameEndReason.PERPETUAL_CHECK_LOSS)
            }
            return GameStatus.Finished(null, GameEndReason.REPETITION_DRAW)
        }
        if (board.halfMoveClock >= 120) {
            return GameStatus.Finished(null, GameEndReason.SIXTY_MOVE_DRAW)
        }
        if (board.attackingPieceCount == 0) {
            return GameStatus.Finished(null, GameEndReason.INSUFFICIENT_MATERIAL_DRAW)
        }
        return if (isInCheck(board, current)) GameStatus.Check(current) else GameStatus.Playing
    }

    private fun appendPseudoLegalMoves(
        piece: Piece,
        from: BoardPos,
        board: XiangqiBoard,
        capturesOnly: Boolean,
        out: MutableList<ChessMove>
    ) {
        val color = piece.color
        val c = from.col
        val r = from.row

        fun tryAdd(tc: Int, tr: Int) {
            if (tc !in 0..8 || tr !in 0..9) return
            val target = board.squares[tr * 9 + tc]
            if (target != null) {
                if (target.color != color) {
                    out.add(ChessMove(from, BoardPos(tr, tc), target))
                }
            } else if (!capturesOnly) {
                out.add(ChessMove(from, BoardPos(tr, tc), null))
            }
        }

        when (piece.type) {
            PieceType.GENERAL -> {
                for (d in orthogonalDirs) {
                    val target = BoardPos(r + d[1], c + d[0])
                    if (target.isInPalace(color)) tryAdd(target.col, target.row)
                }
            }

            PieceType.ADVISOR -> {
                for (d in advisorDirs) {
                    val target = BoardPos(r + d[1], c + d[0])
                    if (target.isInPalace(color)) tryAdd(target.col, target.row)
                }
            }

            PieceType.ELEPHANT -> {
                for (step in elephantSteps) {
                    val tc = c + step[0]
                    val tr = r + step[1]
                    val target = BoardPos(tr, tc)
                    if (!target.isValid || !target.isOnHomeSide(color)) continue
                    val eyeC = c + step[2]
                    val eyeR = r + step[3]
                    if (board.squares[eyeR * 9 + eyeC] == null) {
                        tryAdd(tc, tr)
                    }
                }
            }

            PieceType.HORSE -> {
                for (step in horseSteps) {
                    val tc = c + step[0]
                    val tr = r + step[1]
                    if (tc !in 0..8 || tr !in 0..9) continue
                    val legC = c + step[2]
                    val legR = r + step[3]
                    if (board.squares[legR * 9 + legC] == null) {
                        tryAdd(tc, tr)
                    }
                }
            }

            PieceType.CHARIOT -> {
                for (d in orthogonalDirs) {
                    var tc = c + d[0]
                    var tr = r + d[1]
                    while (tc in 0..8 && tr in 0..9) {
                        val target = board.squares[tr * 9 + tc]
                        if (target != null) {
                            if (target.color != color) {
                                out.add(ChessMove(from, BoardPos(tr, tc), target))
                            }
                            break
                        } else if (!capturesOnly) {
                            out.add(ChessMove(from, BoardPos(tr, tc), null))
                        }
                        tc += d[0]
                        tr += d[1]
                    }
                }
            }

            PieceType.CANNON -> {
                for (d in orthogonalDirs) {
                    var tc = c + d[0]
                    var tr = r + d[1]
                    var hasScreen = false
                    while (tc in 0..8 && tr in 0..9) {
                        val target = board.squares[tr * 9 + tc]
                        if (target != null) {
                            if (!hasScreen) {
                                hasScreen = true
                            } else {
                                if (target.color != color) {
                                    out.add(ChessMove(from, BoardPos(tr, tc), target))
                                }
                                break
                            }
                        } else if (!hasScreen && !capturesOnly) {
                            out.add(ChessMove(from, BoardPos(tr, tc), null))
                        }
                        tc += d[0]
                        tr += d[1]
                    }
                }
            }

            PieceType.PAWN -> {
                val forwardDr = if (color == PieceColor.RED) -1 else 1
                tryAdd(c, r + forwardDr)
                if (from.hasCrossedRiver(color)) {
                    tryAdd(c - 1, r)
                    tryAdd(c + 1, r)
                }
            }
        }
    }
}
