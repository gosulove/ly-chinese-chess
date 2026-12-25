package com.leongyutrading.lychinesechess.core.engine

import com.leongyutrading.lychinesechess.core.model.AIDifficulty
import com.leongyutrading.lychinesechess.core.model.BoardPos
import com.leongyutrading.lychinesechess.core.model.ChessMove
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.isActive
import kotlinx.coroutines.withContext
import kotlin.coroutines.coroutineContext
import kotlin.math.abs
import kotlin.math.max
import kotlin.math.min
import kotlin.random.Random

data class AISearchResult(
    val move: ChessMove,
    val score: Int,
    val depth: Int,
    val nodesVisited: Int,
    val elapsedSeconds: Double,
    val usedOpeningBook: Boolean
)

class XiangqiAI {
    suspend fun findBestMove(board: XiangqiBoard, difficulty: AIDifficulty): AISearchResult? =
        withContext(Dispatchers.Default) {
            val worker = SearchWorker(difficulty, isHint = false) { coroutineContext.isActive }
            worker.search(board.copy())
        }

    suspend fun computeHint(board: XiangqiBoard): AISearchResult? =
        withContext(Dispatchers.Default) {
            val worker = SearchWorker(AIDifficulty.MEDIUM, isHint = true) { coroutineContext.isActive }
            worker.search(board.copy())
        }

    private class SearchWorker(
        private val difficulty: AIDifficulty,
        private val isHint: Boolean,
        private val isJobActive: () -> Boolean
    ) {
        companion object {
            const val INF = 100_000
            const val MATE = 50_000
            const val TT_SIZE = 65_536
            const val TT_MASK = TT_SIZE - 1
            const val MAX_PLY = 64

            const val FLAG_EXACT: Byte = 0
            const val FLAG_LOWER: Byte = 1
            const val FLAG_UPPER: Byte = 2
        }

        private val evalProfile: EvaluationProfile
        private val maxDepth: Int
        private val maxQDepth: Int
        private val timeBudgetNs: Long
        private val openingBookMaxPly: Int

        private val ttKey = LongArray(TT_SIZE)
        private val ttDepth = ShortArray(TT_SIZE) { -1 }
        private val ttScore = IntArray(TT_SIZE)
        private val ttFlag = ByteArray(TT_SIZE)
        private val ttBestMove = IntArray(TT_SIZE) { -1 }

        private val killers = Array(MAX_PLY) { intArrayOf(-1, -1) }
        private val history = IntArray(14 * BoardPos.TOTAL_SQUARES)

        private var startNs = 0L
        private var nodes = 0
        private var timeUp = false

        init {
            if (isHint) {
                evalProfile = EvaluationProfile.FULL_TACTICAL
                maxDepth = 4
                maxQDepth = 4
                timeBudgetNs = 550_000_000L
                openingBookMaxPly = 6
            } else {
                when (difficulty) {
                    AIDifficulty.EASY -> {
                        evalProfile = EvaluationProfile.MATERIAL_ONLY
                        maxDepth = 2
                        maxQDepth = 0
                        timeBudgetNs = 200_000_000L
                        openingBookMaxPly = 0
                    }
                    AIDifficulty.MEDIUM -> {
                        evalProfile = EvaluationProfile.MATERIAL_AND_PST
                        maxDepth = 4
                        maxQDepth = 3
                        timeBudgetNs = 550_000_000L
                        openingBookMaxPly = 4
                    }
                    AIDifficulty.HARD -> {
                        evalProfile = EvaluationProfile.FULL_TACTICAL
                        maxDepth = 6
                        maxQDepth = 8
                        timeBudgetNs = 1_850_000_000L
                        openingBookMaxPly = 8
                    }
                }
            }
        }

        fun search(board: XiangqiBoard): AISearchResult? {
            startNs = System.nanoTime()
            nodes = 0
            timeUp = false

            val rootMoves = XiangqiRules.generateLegalMoves(board.sideToMove, board)
            if (rootMoves.isEmpty()) return null
            if (rootMoves.size == 1) {
                return AISearchResult(rootMoves[0], 0, 1, 1, elapsedSec(), false)
            }

            if (openingBookMaxPly > 0) {
                val bookMove = OpeningBook.lookup(
                    board = board,
                    maxPly = openingBookMaxPly,
                    preferTop = (difficulty == AIDifficulty.HARD || isHint)
                )
                if (bookMove != null) {
                    val eval = XiangqiEvaluator.evaluate(board, evalProfile)
                    return AISearchResult(bookMove, eval, 1, 1, elapsedSec(), true)
                }
            }

            var targetDepth = maxDepth
            if (!isHint && difficulty == AIDifficulty.HARD) {
                val count = board.totalPieceCount
                if (count <= 12) targetDepth = 7 else if (count <= 18) targetDepth = 6
            }

            var completedDepth = 0
            var ranked = rootMoves.map { it to 0 }

            for (depth in 1..targetDepth) {
                if (depth > 1 && shouldStop()) break

                val ordered = if (depth == 1) {
                    orderMoves(rootMoves, board, -1, 0)
                } else {
                    ranked.map { it.first }
                }

                val currentScores = ArrayList<Pair<ChessMove, Int>>(ordered.size)
                var alpha = -INF
                val beta = INF
                var aborted = false

                for ((index, move) in ordered.withIndex()) {
                    board.makeMove(move)
                    val score = if (index == 0 || (!isHint && difficulty != AIDifficulty.HARD)) {
                        -alphaBeta(board, depth - 1, -beta, -alpha, 1)
                    } else {
                        var s = -alphaBeta(board, depth - 1, -alpha - 1, -alpha, 1)
                        if (s > alpha && s < beta && !timeUp) {
                            s = -alphaBeta(board, depth - 1, -beta, -alpha, 1)
                        }
                        s
                    }
                    board.unmakeLastMove()

                    if (timeUp && depth > 1) {
                        aborted = true
                        break
                    }
                    currentScores.add(move to score)
                    if (score > alpha && (isHint || difficulty == AIDifficulty.HARD)) {
                        alpha = score
                    }
                }

                if (!aborted && currentScores.isNotEmpty()) {
                    currentScores.sortByDescending { it.second }
                    ranked = currentScores
                    completedDepth = depth
                    if (abs(currentScores[0].second) >= MATE - 100) break
                } else {
                    break
                }
            }

            val chosen = selectCandidate(ranked)
            return AISearchResult(
                move = chosen.first,
                score = chosen.second,
                depth = max(1, completedDepth),
                nodesVisited = nodes,
                elapsedSeconds = elapsedSec(),
                usedOpeningBook = false
            )
        }

        private fun selectCandidate(ranked: List<Pair<ChessMove, Int>>): Pair<ChessMove, Int> {
            if (isHint || difficulty == AIDifficulty.HARD || ranked.size == 1) return ranked[0]
            val safeRanked = ranked.filter { it.second > -MATE + 500 }
            val effective = if (safeRanked.isNotEmpty()) safeRanked else ranked
            return when (difficulty) {
                AIDifficulty.EASY -> {
                    val pool = effective.take(min(5, effective.size))
                    if (Random.nextDouble() < 0.20 && pool.size >= 3) {
                        pool[Random.nextInt(2, pool.size)]
                    } else {
                        val weights = intArrayOf(45, 25, 15, 10, 5)
                        val sum = (0 until pool.size).sumOf { weights[it] }
                        var roll = Random.nextInt(sum)
                        for (i in pool.indices) {
                            roll -= weights[i]
                            if (roll < 0) return pool[i]
                        }
                        pool[0]
                    }
                }
                AIDifficulty.MEDIUM -> {
                    if (effective.size >= 2 && (effective[0].second - effective[1].second) <= 120) {
                        if (Random.nextBoolean()) effective[0] else effective[1]
                    } else {
                        effective[0]
                    }
                }
                AIDifficulty.HARD -> effective[0]
            }
        }

        private fun alphaBeta(board: XiangqiBoard, depth: Int, initialAlpha: Int, beta: Int, ply: Int): Int {
            nodes++
            if ((nodes and 1023) == 0 && shouldStop()) {
                timeUp = true
                return 0
            }
            if (ply > 0 && board.currentPositionRepetitionCount() >= 2) {
                val violator = XiangqiRules.perpetualCheckLoser(board, minOccurrences = 2)
                if (violator != null) {
                    return if (violator == board.sideToMove) (-MATE + ply + 50) else (MATE - ply - 50)
                }
                return -20
            }
            if (ply >= MAX_PLY - 1) return XiangqiEvaluator.evaluate(board, evalProfile)

            var alpha = initialAlpha
            val origAlpha = initialAlpha

            val ttIdx = (board.zobristHash and TT_MASK.toLong()).toInt()
            var ttMoveKey = -1
            if (ttKey[ttIdx] == board.zobristHash && ttDepth[ttIdx] >= 0) {
                ttMoveKey = ttBestMove[ttIdx]
                if (ttDepth[ttIdx] >= depth) {
                    val cached = restoreMate(ttScore[ttIdx], ply)
                    when (ttFlag[ttIdx]) {
                        FLAG_EXACT -> return cached
                        FLAG_LOWER -> {
                            if (cached >= beta) return cached
                            if (cached > alpha) alpha = cached
                        }
                        FLAG_UPPER -> if (cached <= alpha) return cached
                    }
                }
            }

            val inCheck = XiangqiRules.isInCheck(board, board.sideToMove)
            var effDepth = depth
            if (inCheck && (isHint || difficulty != AIDifficulty.EASY) && ply < 12) {
                effDepth++
            }

            if (effDepth <= 0) {
                return if (maxQDepth > 0) {
                    quiescence(board, alpha, beta, maxQDepth, ply)
                } else {
                    XiangqiEvaluator.evaluate(board, evalProfile)
                }
            }

            val pseudo = XiangqiRules.generatePseudoLegalMoves(board.sideToMove, board)
            val ordered = orderMoves(pseudo, board, ttMoveKey, ply)

            var bestScore = -INF
            var bestKey = -1
            var legalCount = 0
            val mover = board.sideToMove

            for (move in ordered) {
                board.makeMove(move)
                if (XiangqiRules.areGeneralsFacing(board) || XiangqiRules.isInCheck(board, mover)) {
                    board.unmakeLastMove()
                    continue
                }
                legalCount++

                val score = -alphaBeta(board, effDepth - 1, -beta, -alpha, ply + 1)
                board.unmakeLastMove()
                if (timeUp) return 0

                if (score > bestScore) {
                    bestScore = score
                    bestKey = move.compactKey
                    if (score > alpha) {
                        alpha = score
                        if (alpha >= beta) {
                            if (move.capturedPiece == null) {
                                recordKiller(move.compactKey, ply)
                                val attacker = board.pieceAt(move.from)
                                if (attacker != null) {
                                    val hIdx = attacker.zobristPieceIndex * BoardPos.TOTAL_SQUARES + move.to.index
                                    history[hIdx] = min(history[hIdx] + effDepth * effDepth, 30_000)
                                }
                            }
                            break
                        }
                    }
                }
            }

            if (legalCount == 0) return -MATE + ply

            val flag = when {
                bestScore <= origAlpha -> FLAG_UPPER
                bestScore >= beta -> FLAG_LOWER
                else -> FLAG_EXACT
            }
            ttKey[ttIdx] = board.zobristHash
            ttDepth[ttIdx] = effDepth.toShort()
            ttScore[ttIdx] = storeMate(bestScore, ply)
            ttFlag[ttIdx] = flag
            ttBestMove[ttIdx] = bestKey

            return bestScore
        }

        private fun quiescence(board: XiangqiBoard, initialAlpha: Int, beta: Int, qDepth: Int, ply: Int): Int {
            nodes++
            if ((nodes and 1023) == 0 && shouldStop()) {
                timeUp = true
                return 0
            }
            val standPat = XiangqiEvaluator.evaluate(board, evalProfile)
            if (standPat >= beta || qDepth <= 0 || ply >= MAX_PLY - 1) return standPat

            var alpha = max(initialAlpha, standPat)
            val captures = XiangqiRules.generatePseudoLegalMoves(board.sideToMove, board, capturesOnly = true)
            if (captures.isEmpty()) return standPat

            val ordered = orderMoves(captures, board, -1, ply)
            val mover = board.sideToMove

            for (move in ordered) {
                val cap = move.capturedPiece
                if (cap != null && standPat + XiangqiEvaluator.baseValue(cap.type) + 180 < alpha) continue

                board.makeMove(move)
                if (XiangqiRules.areGeneralsFacing(board) || XiangqiRules.isInCheck(board, mover)) {
                    board.unmakeLastMove()
                    continue
                }
                val score = -quiescence(board, -beta, -alpha, qDepth - 1, ply + 1)
                board.unmakeLastMove()
                if (timeUp) return 0

                if (score >= beta) return beta
                if (score > alpha) alpha = score
            }
            return alpha
        }

        private fun orderMoves(moves: List<ChessMove>, board: XiangqiBoard, ttMoveKey: Int, ply: Int): List<ChessMove> {
            if (moves.size <= 1) return moves
            val k1 = if (ply < MAX_PLY) killers[ply][0] else -1
            val k2 = if (ply < MAX_PLY) killers[ply][1] else -1

            return moves.sortedByDescending { move ->
                val key = move.compactKey
                when {
                    key == ttMoveKey -> 1_000_000
                    move.capturedPiece != null -> {
                        val victimVal = XiangqiEvaluator.baseValue(move.capturedPiece.type)
                        val attackerVal = board.squares[move.from.index]?.let { XiangqiEvaluator.baseValue(it.type) } ?: 100
                        500_000 + victimVal * 10 - attackerVal
                    }
                    key == k1 -> 400_000
                    key == k2 -> 350_000
                    else -> {
                        val attacker = board.squares[move.from.index]
                        if (attacker != null) history[attacker.zobristPieceIndex * BoardPos.TOTAL_SQUARES + move.to.index] else 0
                    }
                }
            }
        }

        private fun recordKiller(moveKey: Int, ply: Int) {
            if (ply < MAX_PLY && killers[ply][0] != moveKey) {
                killers[ply][1] = killers[ply][0]
                killers[ply][0] = moveKey
            }
        }

        private fun shouldStop(): Boolean = !isJobActive() || (System.nanoTime() - startNs) >= timeBudgetNs
        private fun elapsedSec(): Double = (System.nanoTime() - startNs) / 1_000_000_000.0
        private fun storeMate(score: Int, ply: Int): Int =
            if (score > MATE - 500) score + ply else if (score < -MATE + 500) score - ply else score
        private fun restoreMate(score: Int, ply: Int): Int =
            if (score > MATE - 500) score - ply else if (score < -MATE + 500) score + ply else score
    }
}
