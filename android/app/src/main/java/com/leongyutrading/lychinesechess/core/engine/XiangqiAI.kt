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

/**
 * 纯 Kotlin 四档中国象棋 AI 引擎（与 iOS 端算法参数完全对齐）
 * 迭代加深 + 时间控制 + 128K 置换表 + 静态搜索（含解将延伸）+ 空着裁剪（NMP）+ PVS/LMR + 杀手/历史启发 + 开局库
 */
class XiangqiAI {
    suspend fun findBestMove(
        board: XiangqiBoard,
        difficulty: AIDifficulty,
        onProgress: ((depth: Int, elapsedSeconds: Double) -> Unit)? = null
    ): AISearchResult? =
        withContext(Dispatchers.Default) {
            val worker = SearchWorker(
                difficulty = difficulty,
                isHint = false,
                isJobActive = { coroutineContext.isActive },
                onProgress = onProgress
            )
            worker.search(board.copy())
        }

    suspend fun computeHint(board: XiangqiBoard): AISearchResult? =
        withContext(Dispatchers.Default) {
            val worker = SearchWorker(
                difficulty = AIDifficulty.HARD,
                isHint = true,
                isJobActive = { coroutineContext.isActive },
                onProgress = null
            )
            worker.search(board.copy())
        }

    private class SearchWorker(
        private val difficulty: AIDifficulty,
        private val isHint: Boolean,
        private val isJobActive: () -> Boolean,
        private val onProgress: ((depth: Int, elapsedSeconds: Double) -> Unit)?
    ) {
        companion object {
            const val INF = 100_000
            const val MATE = 50_000
            const val TT_SIZE = 131_072
            const val TT_MASK = TT_SIZE - 1
            const val MAX_PLY = 64

            const val FLAG_EXACT: Byte = 0
            const val FLAG_LOWER: Byte = 1
            const val FLAG_UPPER: Byte = 2
        }

        private val evalProfile: EvaluationProfile
        private val maxDepth: Int
        private val maxQDepth: Int
        private val softTimeBudgetNs: Long
        private val hardTimeBudgetNs: Long
        private val openingBookMaxPly: Int
        private val useNullMove: Boolean
        private val usePVS: Boolean
        private val useLMR: Boolean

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

        private val isStrictBestTier: Boolean
            get() = isHint || difficulty == AIDifficulty.HARD || difficulty == AIDifficulty.MASTER

        init {
            if (isHint) {
                evalProfile = EvaluationProfile.FULL_TACTICAL
                maxDepth = 6
                maxQDepth = 6
                softTimeBudgetNs = 550_000_000L
                hardTimeBudgetNs = 750_000_000L
                openingBookMaxPly = 8
                useNullMove = true
                usePVS = true
                useLMR = true
            } else {
                when (difficulty) {
                    AIDifficulty.EASY -> {
                        evalProfile = EvaluationProfile.MATERIAL_ONLY
                        maxDepth = 2
                        maxQDepth = 0
                        softTimeBudgetNs = 200_000_000L
                        hardTimeBudgetNs = 250_000_000L
                        openingBookMaxPly = 0
                        useNullMove = false
                        usePVS = false
                        useLMR = false
                    }
                    AIDifficulty.MEDIUM -> {
                        evalProfile = EvaluationProfile.MATERIAL_AND_PST
                        maxDepth = 4
                        maxQDepth = 4
                        softTimeBudgetNs = 500_000_000L
                        hardTimeBudgetNs = 650_000_000L
                        openingBookMaxPly = 6
                        useNullMove = false
                        usePVS = false
                        useLMR = false
                    }
                    AIDifficulty.HARD -> {
                        evalProfile = EvaluationProfile.FULL_TACTICAL
                        maxDepth = 9
                        maxQDepth = 8
                        softTimeBudgetNs = 1_500_000_000L
                        hardTimeBudgetNs = 2_000_000_000L
                        openingBookMaxPly = 10
                        useNullMove = true
                        usePVS = true
                        useLMR = true
                    }
                    AIDifficulty.MASTER -> {
                        evalProfile = EvaluationProfile.FULL_TACTICAL
                        maxDepth = 12
                        maxQDepth = 10
                        softTimeBudgetNs = 2_650_000_000L
                        hardTimeBudgetNs = 3_450_000_000L
                        openingBookMaxPly = 14
                        useNullMove = true
                        usePVS = true
                        useLMR = true
                    }
                }
            }
        }

        private data class RootIteration(
            val scores: List<Pair<ChessMove, Int>>,
            val aborted: Boolean
        )

        fun search(board: XiangqiBoard): AISearchResult? {
            startNs = System.nanoTime()
            nodes = 0
            timeUp = false

            val rootMoves = XiangqiRules.generateLegalMoves(board.sideToMove, board)
            if (rootMoves.isEmpty()) return null
            if (rootMoves.size == 1) {
                return AISearchResult(rootMoves[0], 0, 1, 1, elapsedSec(), false)
            }

            // 1. 开局库查询（初级关闭，中级 6 半回合，高级 10 半回合，大师 14 半回合）
            if (openingBookMaxPly > 0) {
                val bookMove = OpeningBook.lookup(
                    board = board,
                    maxPly = openingBookMaxPly,
                    preferTop = isStrictBestTier
                )
                if (bookMove != null) {
                    return AISearchResult(
                        move = bookMove,
                        score = XiangqiEvaluator.evaluate(board, evalProfile),
                        depth = 1,
                        nodesVisited = 1,
                        elapsedSeconds = elapsedSec(),
                        usedOpeningBook = true
                    )
                }
            }

            var completedDepth = 0
            var ranked = rootMoves.map { it to 0 }
            var bestScoreSoFar = 0

            // 2. 迭代加深搜索 + Aspiration Window
            for (depth in 1..maxDepth) {
                val elapsedBefore = System.nanoTime() - startNs
                if (depth > 1) {
                    if (!isJobActive() || elapsedBefore >= hardTimeBudgetNs) break
                    if (depth >= 3 && elapsedBefore >= (softTimeBudgetNs * 0.62).toLong()) break
                }

                val ordered = if (depth == 1) {
                    orderMoves(rootMoves, board, -1, 0)
                } else {
                    ranked.map { it.first }
                }

                var alpha = -INF
                var beta = INF
                val useAspiration = isStrictBestTier && depth >= 4 && abs(bestScoreSoFar) < MATE - 500
                if (useAspiration) {
                    alpha = bestScoreSoFar - 75
                    beta = bestScoreSoFar + 75
                }

                var iter = searchRoot(board, ordered, depth, alpha, beta)
                if (useAspiration && !iter.aborted && iter.scores.isNotEmpty()) {
                    val topScore = iter.scores[0].second
                    if (topScore <= alpha || topScore >= beta) {
                        iter = searchRoot(board, ordered, depth, -INF, INF)
                    }
                }

                if (!iter.aborted && iter.scores.isNotEmpty()) {
                    ranked = iter.scores
                    bestScoreSoFar = ranked[0].second
                    completedDepth = depth
                    val elapsedNow = elapsedSec()
                    if (depth >= 2 && elapsedNow >= 0.12) {
                        onProgress?.invoke(completedDepth, elapsedNow)
                    }
                    if (abs(bestScoreSoFar) >= MATE - 200) break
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

        private fun searchRoot(
            board: XiangqiBoard,
            ordered: List<ChessMove>,
            depth: Int,
            initialAlpha: Int,
            beta: Int
        ): RootIteration {
            val currentScores = ArrayList<Pair<ChessMove, Int>>(ordered.size)
            var alpha = initialAlpha

            for ((index, move) in ordered.withIndex()) {
                board.makeMove(move)
                val score = if (index == 0 || !isStrictBestTier) {
                    -alphaBeta(board, depth - 1, -beta, -alpha, 1, allowNullMove = true)
                } else {
                    var s = -alphaBeta(board, depth - 1, -alpha - 1, -alpha, 1, allowNullMove = true)
                    if (s > alpha && s < beta && !timeUp) {
                        s = -alphaBeta(board, depth - 1, -beta, -alpha, 1, allowNullMove = true)
                    }
                    s
                }
                board.unmakeLastMove()

                if (timeUp && depth > 1) {
                    return RootIteration(currentScores, aborted = true)
                }
                currentScores.add(move to score)
                if (score > alpha && isStrictBestTier) {
                    alpha = score
                    if (alpha >= beta) break
                }
            }

            currentScores.sortByDescending { it.second }
            return RootIteration(currentScores, aborted = false)
        }

        private fun selectCandidate(ranked: List<Pair<ChessMove, Int>>): Pair<ChessMove, Int> {
            if (isStrictBestTier || ranked.size == 1) return ranked[0]
            val safe = ranked.filter { it.second > -MATE + 500 }
            val effective = if (safe.isEmpty()) ranked else safe
            return when (difficulty) {
                AIDifficulty.EASY -> {
                    val pool = effective.take(min(5, effective.size))
                    if (Random.nextDouble() < 0.20 && pool.size >= 3) {
                        pool[Random.nextInt(2, pool.size)]
                    } else {
                        val weights = intArrayOf(45, 25, 15, 10, 5)
                        var sum = 0
                        for (i in pool.indices) sum += weights[i]
                        var roll = Random.nextInt(sum)
                        var picked = pool[0]
                        for (i in pool.indices) {
                            roll -= weights[i]
                            if (roll < 0) { picked = pool[i]; break }
                        }
                        picked
                    }
                }
                AIDifficulty.MEDIUM -> {
                    if (effective.size >= 2 && (effective[0].second - effective[1].second) <= 120) {
                        if (Random.nextBoolean()) effective[0] else effective[1]
                    } else effective[0]
                }
                AIDifficulty.HARD, AIDifficulty.MASTER -> effective[0]
            }
        }

        private fun alphaBeta(
            board: XiangqiBoard,
            depth: Int,
            initialAlpha: Int,
            beta: Int,
            ply: Int,
            allowNullMove: Boolean
        ): Int {
            nodes++
            if ((nodes and 1023) == 0 && shouldStop()) {
                timeUp = true
                return 0
            }

            // 搜索树内重复局面检测：严禁 AI 劣势时刷长将逃败，长将方直接按判负重罚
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
            val isPVNode = (beta - alpha) > 1

            // 1. 置换表查询
            val ttIdx = (board.zobristHash and TT_MASK.toLong()).toInt()
            var ttMoveKey = -1
            if (ttDepth[ttIdx] >= 0 && ttKey[ttIdx] == board.zobristHash) {
                ttMoveKey = ttBestMove[ttIdx]
                if (!isPVNode && ttDepth[ttIdx] >= depth) {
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
            if (inCheck && (isHint || difficulty != AIDifficulty.EASY) && ply < 16) {
                effDepth++
            }

            if (effDepth <= 0) {
                return if (maxQDepth > 0) quiescence(board, alpha, beta, maxQDepth, ply)
                else XiangqiEvaluator.evaluate(board, evalProfile)
            }

            // 2. 空着裁剪（Null Move Pruning）：非 PV、未被将军、深度 >= 3 且保有大子
            if (useNullMove && allowNullMove && !isPVNode && !inCheck && effDepth >= 3 &&
                board.hasNonPawnMajorPiece(board.sideToMove)
            ) {
                val reduction = if (effDepth >= 6) 3 else 2
                board.makeNullMove()
                val nullScore = -alphaBeta(
                    board = board,
                    depth = effDepth - 1 - reduction,
                    initialAlpha = -beta,
                    beta = -beta + 1,
                    ply = ply + 1,
                    allowNullMove = false
                )
                board.unmakeNullMove()
                if (timeUp) return 0
                if (nullScore >= beta && nullScore < MATE - 500) {
                    return beta
                }
            }

            val pseudo = XiangqiRules.generatePseudoLegalMoves(board.sideToMove, board)
            val ordered = orderMoves(pseudo, board, ttMoveKey, ply)
            val k1 = if (ply < MAX_PLY) killers[ply][0] else -1
            val k2 = if (ply < MAX_PLY) killers[ply][1] else -1

            var bestScore = -INF
            var bestMoveKey = -1
            var legalCount = 0
            val mover = board.sideToMove

            for (move in ordered) {
                board.makeMove(move)
                if (XiangqiRules.areGeneralsFacing(board) || XiangqiRules.isInCheck(board, mover)) {
                    board.unmakeLastMove()
                    continue
                }
                legalCount++

                val score = if (legalCount == 1 || !usePVS) {
                    -alphaBeta(board, effDepth - 1, -beta, -alpha, ply + 1, allowNullMove = true)
                } else {
                    val givesCheck = XiangqiRules.isInCheck(board, board.sideToMove)
                    val canReduce = useLMR && effDepth >= 3 && legalCount >= 4 &&
                        !inCheck && !givesCheck && move.capturedPiece == null &&
                        move.compactKey != k1 && move.compactKey != k2

                    val reducedDepth = if (canReduce) {
                        val r = if (effDepth >= 6 && legalCount >= 10) 2 else 1
                        max(1, effDepth - 1 - r)
                    } else {
                        effDepth - 1
                    }

                    var s = -alphaBeta(board, reducedDepth, -alpha - 1, -alpha, ply + 1, allowNullMove = true)
                    if (canReduce && s > alpha && !timeUp) {
                        s = -alphaBeta(board, effDepth - 1, -alpha - 1, -alpha, ply + 1, allowNullMove = true)
                    }
                    if (s > alpha && s < beta && !timeUp) {
                        s = -alphaBeta(board, effDepth - 1, -beta, -alpha, ply + 1, allowNullMove = true)
                    }
                    s
                }
                board.unmakeLastMove()

                if (timeUp) return 0

                if (score > bestScore) {
                    bestScore = score
                    bestMoveKey = move.compactKey
                    if (score > alpha) {
                        alpha = score
                        if (alpha >= beta) {
                            if (move.capturedPiece == null) {
                                recordKiller(move.compactKey, ply)
                                val moved = board.pieceAt(move.from)
                                if (moved != null) {
                                    val hIdx = moved.zobristPieceIndex * BoardPos.TOTAL_SQUARES + move.to.index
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
            if (ttDepth[ttIdx] < 0 || ttKey[ttIdx] == board.zobristHash || effDepth.toShort() >= ttDepth[ttIdx] - 1) {
                ttKey[ttIdx] = board.zobristHash
                ttDepth[ttIdx] = effDepth.toShort()
                ttScore[ttIdx] = storeMate(bestScore, ply)
                ttFlag[ttIdx] = flag
                ttBestMove[ttIdx] = bestMoveKey
            }
            return bestScore
        }

        private fun quiescence(
            board: XiangqiBoard,
            initialAlpha: Int,
            beta: Int,
            qDepth: Int,
            ply: Int
        ): Int {
            nodes++
            if ((nodes and 1023) == 0 && shouldStop()) {
                timeUp = true
                return 0
            }
            if (ply >= MAX_PLY - 1) return XiangqiEvaluator.evaluate(board, evalProfile)

            val inCheck = XiangqiRules.isInCheck(board, board.sideToMove)
            var alpha = initialAlpha

            // 被将军时不直接静态评估，搜索所有合法应将着法以消除地平线效应
            if (inCheck && qDepth > -4) {
                val evasions = XiangqiRules.generatePseudoLegalMoves(board.sideToMove, board)
                val ordered = orderMoves(evasions, board, -1, ply)
                val mover = board.sideToMove
                var legalCount = 0

                for (move in ordered) {
                    board.makeMove(move)
                    if (XiangqiRules.areGeneralsFacing(board) || XiangqiRules.isInCheck(board, mover)) {
                        board.unmakeLastMove()
                        continue
                    }
                    legalCount++
                    val score = -quiescence(board, -beta, -alpha, qDepth - 1, ply + 1)
                    board.unmakeLastMove()
                    if (timeUp) return 0
                    if (score >= beta) return beta
                    if (score > alpha) alpha = score
                }
                if (legalCount == 0) return -MATE + ply
                return alpha
            }

            val standPat = XiangqiEvaluator.evaluate(board, evalProfile)
            if (standPat >= beta || qDepth <= 0) return standPat
            if (standPat > alpha) alpha = standPat

            val captures = XiangqiRules.generatePseudoLegalMoves(board.sideToMove, board, capturesOnly = true)
            if (captures.isEmpty()) return standPat

            val ordered = orderMoves(captures, board, -1, ply)
            val mover = board.sideToMove
            for (move in ordered) {
                val cap = move.capturedPiece
                if (cap != null && standPat + XiangqiEvaluator.baseValue(cap.type) + 220 < alpha) {
                    continue
                }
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

        private fun orderMoves(
            moves: List<ChessMove>,
            board: XiangqiBoard,
            ttMoveKey: Int,
            ply: Int
        ): List<ChessMove> {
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
            if (ply >= MAX_PLY) return
            if (killers[ply][0] != moveKey) {
                killers[ply][1] = killers[ply][0]
                killers[ply][0] = moveKey
            }
        }

        private fun shouldStop(): Boolean =
            !isJobActive() || (System.nanoTime() - startNs) >= hardTimeBudgetNs

        private fun elapsedSec(): Double =
            (System.nanoTime() - startNs) / 1_000_000_000.0

        private fun storeMate(score: Int, ply: Int): Int = when {
            score > MATE - 500 -> score + ply
            score < -MATE + 500 -> score - ply
            else -> score
        }

        private fun restoreMate(score: Int, ply: Int): Int = when {
            score > MATE - 500 -> score - ply
            score < -MATE + 500 -> score + ply
            else -> score
        }
    }
}
