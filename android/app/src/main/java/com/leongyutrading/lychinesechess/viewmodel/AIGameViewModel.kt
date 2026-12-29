package com.leongyutrading.lychinesechess.viewmodel

import com.leongyutrading.lychinesechess.core.engine.XiangqiAI
import com.leongyutrading.lychinesechess.core.engine.XiangqiBoard
import com.leongyutrading.lychinesechess.core.engine.XiangqiEvaluator
import com.leongyutrading.lychinesechess.core.engine.XiangqiRules
import com.leongyutrading.lychinesechess.core.model.AIDifficulty
import com.leongyutrading.lychinesechess.core.model.BoardPos
import com.leongyutrading.lychinesechess.core.model.CaptureEffectEvent
import com.leongyutrading.lychinesechess.core.model.ChessMove
import com.leongyutrading.lychinesechess.core.model.GameEndReason
import com.leongyutrading.lychinesechess.core.model.GameStatus
import com.leongyutrading.lychinesechess.core.model.MatchRecord
import com.leongyutrading.lychinesechess.core.model.Piece
import com.leongyutrading.lychinesechess.core.model.PieceColor
import com.leongyutrading.lychinesechess.core.model.PlayerMatchResult
import com.leongyutrading.lychinesechess.core.service.RatingStore
import com.leongyutrading.lychinesechess.core.service.SoundHapticManager
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.Job
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.cancel
import kotlinx.coroutines.delay
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.isActive
import kotlinx.coroutines.launch
import kotlin.math.abs

data class AIGameUiState(
    val squares: List<Piece?> = XiangqiBoard().squares.toList(),
    val sideToMove: PieceColor = PieceColor.RED,
    val difficulty: AIDifficulty = AIDifficulty.MEDIUM,
    val playerSide: PieceColor = PieceColor.RED,
    val status: GameStatus = GameStatus.Playing,
    val selectedPos: BoardPos? = null,
    val legalTargets: Set<BoardPos> = emptySet(),
    val lastMove: ChessMove? = null,
    val hintMove: ChessMove? = null,
    val isAIThinking: Boolean = false,
    val isHintComputing: Boolean = false,
    val aiStatusLine: String = "等待走子",
    val evaluationScore: Double = 0.0,
    val totalElapsedSeconds: Int = 0,
    val playerElapsedSeconds: Int = 0,
    val aiElapsedSeconds: Int = 0,
    val plyCount: Int = 0,
    val halfMoveClock: Int = 0,
    val showCheckBanner: Boolean = false,
    val showCheckmateBanner: Boolean = false,
    val checkmateSubtitle: String = "",
    val activeCaptureEffect: CaptureEffectEvent? = null,
    val toastMessage: String? = null,
    val showSettlementModal: Boolean = false,
    val settlementRecord: MatchRecord? = null
) {
    val aiSide: PieceColor get() = playerSide.opposite
    val isPlayersTurn: Boolean get() = !status.isFinished && sideToMove == playerSide && !isAIThinking
    val hasPlayerMadeMove: Boolean get() = if (playerSide == PieceColor.RED) plyCount >= 1 else plyCount >= 2
    val canUndo: Boolean
        get() = !isAIThinking && !status.isFinished &&
            (if (playerSide == PieceColor.RED) plyCount >= 2 else plyCount >= 3)
    val canRequestHint: Boolean get() = isPlayersTurn && !isHintComputing
    val canOfferDraw: Boolean get() = !status.isFinished && !isAIThinking
    val showStalemateDrawHint: Boolean get() = !status.isFinished && halfMoveClock >= 25
    val formattedEvalText: String get() = if (abs(evaluationScore) < 0.05) "0.0" else "%+.1f".format(evaluationScore)
    val turnStatusText: String
        get() = when (val st = status) {
            is GameStatus.Finished -> if (st.winner != null) "${st.winner.displayName}获胜（${st.reason.title}）" else st.reason.title
            is GameStatus.Check -> "${st.side.displayName}被将军，请应将"
            GameStatus.Playing -> if (isAIThinking) "AI 正在思考..." else "轮到${sideToMove.displayName}走子"
        }
}

class AIGameController(
    private val ratingStore: RatingStore,
    private val soundHaptic: SoundHapticManager
) {
    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.Main.immediate)
    private val ai = XiangqiAI()

    private var board = XiangqiBoard()
    private var aiJob: Job? = null
    private var hintJob: Job? = null
    private var timerJob: Job? = null
    private var checkBannerJob: Job? = null
    private var checkmateRevealJob: Job? = null
    private var captureEffectJob: Job? = null
    private var toastJob: Job? = null
    private var hasRecordedMatch = false

    private val _uiState = MutableStateFlow(AIGameUiState())
    val uiState: StateFlow<AIGameUiState> = _uiState.asStateFlow()

    fun startNewGame(difficulty: AIDifficulty, playerSide: PieceColor) {
        cancelTasks()
        board = XiangqiBoard()
        hasRecordedMatch = false
        _uiState.value = AIGameUiState(
            squares = board.squares.toList(),
            sideToMove = board.sideToMove,
            difficulty = difficulty,
            playerSide = playerSide,
            status = GameStatus.Playing,
            evaluationScore = XiangqiEvaluator.displayScoreForRed(board),
            aiStatusLine = "等待走子"
        )
        startClock()
        if (playerSide == PieceColor.BLACK) {
            scheduleAIMove()
        }
    }

    fun handleTap(pos: BoardPos) {
        val state = _uiState.value
        if (!state.isPlayersTurn || !pos.isValid) return

        val selected = state.selectedPos
        if (selected != null && state.legalTargets.contains(pos)) {
            val move = XiangqiRules.validateMove(selected, pos, board)
            if (move != null) {
                commitMove(move, byPlayer = true)
                return
            }
        }

        val piece = board.pieceAt(pos)
        if (piece != null && piece.color == state.playerSide) {
            selectPiece(pos)
            return
        }
        clearSelection()
    }

    fun selectPiece(pos: BoardPos) {
        val state = _uiState.value
        if (!state.isPlayersTurn) return
        val piece = board.pieceAt(pos) ?: return
        if (piece.color != state.playerSide) return

        val targets = XiangqiRules.legalMovesFrom(pos, board).map { it.to }.toSet()
        _uiState.value = state.copy(selectedPos = pos, legalTargets = targets)
        playEffect(SoundHapticManager.Effect.SELECT)
    }

    fun attemptDragMove(from: BoardPos, to: BoardPos): Boolean {
        val state = _uiState.value
        if (!state.isPlayersTurn || from == to) return false
        val move = XiangqiRules.validateMove(from, to, board) ?: return false
        commitMove(move, byPlayer = true)
        return true
    }

    fun clearSelection() {
        _uiState.value = _uiState.value.copy(selectedPos = null, legalTargets = emptySet())
    }

    fun undoMove() {
        val state = _uiState.value
        if (!state.canUndo) return
        hintJob?.cancel()
        captureEffectJob?.cancel()
        board.unmakeLastMove()
        board.unmakeLastMove()
        val st = XiangqiRules.evaluateStatus(board)
        _uiState.value = state.copy(
            squares = board.squares.toList(),
            sideToMove = board.sideToMove,
            status = st,
            selectedPos = null,
            legalTargets = emptySet(),
            lastMove = board.lastMove,
            hintMove = null,
            isHintComputing = false,
            activeCaptureEffect = null,
            plyCount = board.plyCount,
            halfMoveClock = board.halfMoveClock,
            evaluationScore = XiangqiEvaluator.displayScoreForRed(board),
            aiStatusLine = "已悔棋 · 等待走子"
        )
        playEffect(SoundHapticManager.Effect.SELECT)
    }

    fun requestHint() {
        val state = _uiState.value
        if (!state.canRequestHint) return
        hintJob?.cancel()
        _uiState.value = state.copy(isHintComputing = true, hintMove = null)
        val snapshot = board.copy()
        hintJob = scope.launch {
            val result = ai.computeHint(snapshot)
            if (!isActive) return@launch
            if (result != null) {
                val targets = XiangqiRules.legalMovesFrom(result.move.from, board).map { it.to }.toSet()
                _uiState.value = _uiState.value.copy(
                    isHintComputing = false,
                    hintMove = result.move,
                    selectedPos = result.move.from,
                    legalTargets = targets
                )
            } else {
                _uiState.value = _uiState.value.copy(isHintComputing = false)
            }
        }
    }

    /**
     * 玩家向 AI 发起求和：评估分接近 0（-0.5 ~ +0.5）且连续 15 回合以上无吃子或仅剩极少残子时同意，否则提示拒绝
     */
    fun offerDraw() {
        val state = _uiState.value
        if (!state.canOfferDraw) return
        val evalBalanced = abs(state.evaluationScore) <= 0.5
        val longNoCapture = board.halfMoveClock >= 30
        val sparseEndgame = board.totalPieceCount <= 6
        if (evalBalanced && (longNoCapture || sparseEndgame)) {
            cancelTasks()
            finishGame(winner = null, reason = GameEndReason.AGREED_DRAW)
        } else {
            showToast("AI 拒绝求和")
        }
    }

    fun resign() {
        val state = _uiState.value
        if (state.status.isFinished) return
        cancelTasks()
        finishGame(winner = state.aiSide, reason = GameEndReason.RESIGNATION)
    }

    private fun showToast(message: String) {
        toastJob?.cancel()
        _uiState.value = _uiState.value.copy(toastMessage = message)
        toastJob = scope.launch {
            delay(2400L)
            _uiState.value = _uiState.value.copy(toastMessage = null)
        }
    }

    fun dismissSettlement() {
        _uiState.value = _uiState.value.copy(showSettlementModal = false)
    }

    fun stop() {
        cancelTasks()
    }

    fun dispose() {
        scope.cancel()
    }

    private fun commitMove(move: ChessMove, byPlayer: Boolean) {
        val attacker = board.pieceAt(move.from)
        val captured = move.capturedPiece ?: board.pieceAt(move.to)
        board.makeMove(move)
        hintJob?.cancel()
        val nextStatus = XiangqiRules.evaluateStatus(board)
        _uiState.value = _uiState.value.copy(
            squares = board.squares.toList(),
            sideToMove = board.sideToMove,
            status = nextStatus,
            selectedPos = null,
            legalTargets = emptySet(),
            lastMove = move,
            hintMove = null,
            isHintComputing = false,
            plyCount = board.plyCount,
            halfMoveClock = board.halfMoveClock,
            evaluationScore = XiangqiEvaluator.displayScoreForRed(board)
        )
        if (captured != null && attacker != null) {
            triggerCaptureEffect(move.from, move.to, attacker, captured)
        }

        when (nextStatus) {
            is GameStatus.Finished -> {
                if (captured != null) playEffect(SoundHapticManager.Effect.CAPTURE)
                finishGame(nextStatus.winner, nextStatus.reason)
                return
            }
            is GameStatus.Check -> {
                if (captured != null) playEffect(SoundHapticManager.Effect.CAPTURE)
                playEffect(SoundHapticManager.Effect.CHECK)
                triggerCheckBanner()
            }
            GameStatus.Playing -> {
                val eff = if (captured != null) SoundHapticManager.Effect.CAPTURE else SoundHapticManager.Effect.MOVE
                playEffect(eff)
            }
        }

        if (byPlayer) {
            scheduleAIMove()
        }
    }

    private fun triggerCaptureEffect(
        fromPos: BoardPos,
        position: BoardPos,
        attacker: Piece,
        capturedPiece: Piece
    ) {
        captureEffectJob?.cancel()
        val event = CaptureEffectEvent(
            fromPosition = fromPos,
            position = position,
            attackerPiece = attacker,
            capturedPiece = capturedPiece
        )
        _uiState.value = _uiState.value.copy(activeCaptureEffect = event)
        captureEffectJob = scope.launch {
            delay(560L)
            if (!isActive) return@launch
            if (_uiState.value.activeCaptureEffect?.id == event.id) {
                _uiState.value = _uiState.value.copy(activeCaptureEffect = null)
            }
        }
    }

    private fun scheduleAIMove() {
        val state = _uiState.value
        if (state.status.isFinished || board.sideToMove != state.aiSide) return
        aiJob?.cancel()
        _uiState.value = state.copy(isAIThinking = true, aiStatusLine = "思考中...")

        val snapshot = board.copy()
        val diff = state.difficulty

        aiJob = scope.launch {
            val startMs = System.currentTimeMillis()
            val result = ai.findBestMove(snapshot, diff) { depth, elapsed ->
                scope.launch {
                    val cur = _uiState.value
                    if (cur.isAIThinking) {
                        _uiState.value = cur.copy(
                            aiStatusLine = "思考中 · 深度 %d 层 · %.1fs".format(depth, elapsed)
                        )
                    }
                }
            }
            val minDelay = when (diff) {
                AIDifficulty.EASY -> 140L
                AIDifficulty.MEDIUM -> 280L
                AIDifficulty.HARD -> 320L
                AIDifficulty.MASTER -> 350L
            }
            val elapsed = System.currentTimeMillis() - startMs
            if (elapsed < minDelay) {
                delay(minDelay - elapsed)
            }
            if (!isActive) return@launch

            if (result == null) {
                val st = XiangqiRules.evaluateStatus(board)
                _uiState.value = _uiState.value.copy(isAIThinking = false, status = st)
                if (st is GameStatus.Finished) finishGame(st.winner, st.reason)
                return@launch
            }

            val shownSec = maxOf(0.1, (System.currentTimeMillis() - startMs) / 1000.0)
            val statusStr = if (result.usedOpeningBook) {
                "开局库 · %.1fs".format(shownSec)
            } else {
                "深度 %d 层 · %.1fs".format(result.depth, shownSec)
            }
            _uiState.value = _uiState.value.copy(isAIThinking = false, aiStatusLine = statusStr)
            commitMove(result.move, byPlayer = false)
        }
    }

    private fun finishGame(winner: PieceColor?, reason: GameEndReason) {
        timerJob?.cancel()
        checkBannerJob?.cancel()
        if (hasRecordedMatch) return
        hasRecordedMatch = true

        val state = _uiState.value
        val result = when {
            winner == null -> PlayerMatchResult.DRAW
            winner == state.playerSide -> PlayerMatchResult.WIN
            else -> PlayerMatchResult.LOSS
        }
        val rounds = ((board.plyCount + 1) / 2).coerceAtLeast(1)
        val record = ratingStore.recordMatch(
            difficulty = state.difficulty,
            playerSide = state.playerSide,
            result = result,
            endReason = reason,
            totalRounds = rounds,
            durationSeconds = state.totalElapsedSeconds
        )
        val resultEffect = if (result == PlayerMatchResult.WIN) SoundHapticManager.Effect.VICTORY else SoundHapticManager.Effect.DEFEAT

        if (reason == GameEndReason.CHECKMATE || reason == GameEndReason.STALEMATE) {
            val subtitle = if (winner != null) {
                if (reason == GameEndReason.STALEMATE) "${winner.displayName}胜 · 困毙" else "${winner.displayName}绝杀获胜"
            } else {
                reason.title
            }
            _uiState.value = state.copy(
                status = GameStatus.Finished(winner, reason),
                isAIThinking = false,
                selectedPos = null,
                legalTargets = emptySet(),
                showCheckBanner = false,
                showCheckmateBanner = true,
                checkmateSubtitle = subtitle,
                showSettlementModal = false,
                settlementRecord = record
            )
            playEffect(SoundHapticManager.Effect.CHECK)

            checkmateRevealJob?.cancel()
            checkmateRevealJob = scope.launch {
                delay(3000L)
                if (!isActive) return@launch
                _uiState.value = _uiState.value.copy(
                    showCheckmateBanner = false,
                    showSettlementModal = true
                )
                playEffect(resultEffect)
            }
        } else {
            _uiState.value = state.copy(
                status = GameStatus.Finished(winner, reason),
                isAIThinking = false,
                selectedPos = null,
                legalTargets = emptySet(),
                showCheckBanner = false,
                showCheckmateBanner = false,
                showSettlementModal = true,
                settlementRecord = record
            )
            playEffect(resultEffect)
        }
    }

    private fun triggerCheckBanner() {
        checkBannerJob?.cancel()
        _uiState.value = _uiState.value.copy(showCheckBanner = true)
        checkBannerJob = scope.launch {
            delay(1350L)
            _uiState.value = _uiState.value.copy(showCheckBanner = false)
        }
    }

    private fun startClock() {
        timerJob?.cancel()
        timerJob = scope.launch {
            while (isActive) {
                delay(1000L)
                val st = _uiState.value
                if (st.status.isFinished) break
                val isPlayer = st.sideToMove == st.playerSide
                _uiState.value = st.copy(
                    totalElapsedSeconds = st.totalElapsedSeconds + 1,
                    playerElapsedSeconds = if (isPlayer) st.playerElapsedSeconds + 1 else st.playerElapsedSeconds,
                    aiElapsedSeconds = if (!isPlayer) st.aiElapsedSeconds + 1 else st.aiElapsedSeconds
                )
            }
        }
    }

    private fun cancelTasks() {
        aiJob?.cancel()
        hintJob?.cancel()
        timerJob?.cancel()
        checkBannerJob?.cancel()
        checkmateRevealJob?.cancel()
        captureEffectJob?.cancel()
        toastJob?.cancel()
    }

    private fun playEffect(effect: SoundHapticManager.Effect) {
        val profile = ratingStore.state.value
        soundHaptic.play(effect, profile.soundEnabled, profile.hapticsEnabled)
    }
}
