package com.leongyutrading.lychinesechess.viewmodel

import com.leongyutrading.lychinesechess.core.engine.XiangqiBoard
import com.leongyutrading.lychinesechess.core.engine.XiangqiRules
import com.leongyutrading.lychinesechess.core.model.BoardPos
import com.leongyutrading.lychinesechess.core.model.CaptureEffectEvent
import com.leongyutrading.lychinesechess.core.model.ChessMove
import com.leongyutrading.lychinesechess.core.model.GameEndReason
import com.leongyutrading.lychinesechess.core.model.GameStatus
import com.leongyutrading.lychinesechess.core.model.OnlineTimeControl
import com.leongyutrading.lychinesechess.core.model.Piece
import com.leongyutrading.lychinesechess.core.model.PieceColor
import com.leongyutrading.lychinesechess.core.model.PlayerMatchResult
import com.leongyutrading.lychinesechess.core.model.formatClock
import com.leongyutrading.lychinesechess.core.service.OnlineChessClient
import com.leongyutrading.lychinesechess.core.service.OnlineConnectionState
import com.leongyutrading.lychinesechess.core.service.OnlineServerEvent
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

enum class OnlineIncomingRequest {
    UNDO, DRAW, REMATCH
}

data class OnlineSettlementSummary(
    val roomCode: String,
    val winner: PieceColor?,
    val mySide: PieceColor,
    val redName: String,
    val blackName: String,
    val reason: GameEndReason,
    val totalRounds: Int,
    val durationSeconds: Int
) {
    val playerResult: PlayerMatchResult
        get() = when {
            winner == null -> PlayerMatchResult.DRAW
            winner == mySide -> PlayerMatchResult.WIN
            else -> PlayerMatchResult.LOSS
        }
}

data class OnlineGameUiState(
    val connectionState: OnlineConnectionState = OnlineConnectionState.DISCONNECTED,
    val roomCode: String = "",
    val isWaitingForOpponent: Boolean = false,
    val isInActiveMatch: Boolean = false,
    val opponentOnline: Boolean = false,
    val mySide: PieceColor = PieceColor.RED,
    val redName: String = "红方",
    val blackName: String = "黑方",
    val squares: List<Piece?> = XiangqiBoard().squares.toList(),
    val sideToMove: PieceColor = PieceColor.RED,
    val status: GameStatus = GameStatus.Playing,
    val selectedPos: BoardPos? = null,
    val legalTargets: Set<BoardPos> = emptySet(),
    val lastMove: ChessMove? = null,
    val plyCount: Int = 0,
    val halfMoveClock: Int = 0,
    val totalElapsedSeconds: Int = 0,
    val myElapsedSeconds: Int = 0,
    val opponentElapsedSeconds: Int = 0,
    val selectedTimeControl: OnlineTimeControl = OnlineTimeControl(),
    val activeTimeControl: OnlineTimeControl = OnlineTimeControl(),
    val myTotalRemainingSeconds: Int = OnlineTimeControl().totalTimeSeconds,
    val opponentTotalRemainingSeconds: Int = OnlineTimeControl().totalTimeSeconds,
    val currentMoveRemainingSeconds: Int = OnlineTimeControl().moveTimeSeconds,
    val incomingRequest: OnlineIncomingRequest? = null,
    val settlement: OnlineSettlementSummary? = null,
    val showSettlementModal: Boolean = false,
    val showCheckBanner: Boolean = false,
    val showCheckmateBanner: Boolean = false,
    val checkmateSubtitle: String = "",
    val activeCaptureEffect: CaptureEffectEvent? = null,
    val toastMessage: String? = null,
    val lobbyErrorMessage: String? = null,
    val waitingForUndoReply: Boolean = false,
    val waitingForDrawReply: Boolean = false,
    val waitingForRematchReply: Boolean = false,
    val isSubmittingRoomAction: Boolean = false
) {
    val opponentSide: PieceColor get() = mySide.opposite
    val myDisplayName: String get() = if (mySide == PieceColor.RED) redName else blackName
    val opponentDisplayName: String get() = if (mySide == PieceColor.RED) blackName else redName
    val isMyTurn: Boolean
        get() = !status.isFinished && sideToMove == mySide && opponentOnline &&
            connectionState == OnlineConnectionState.CONNECTED
    val canRequestUndo: Boolean
        get() = !status.isFinished && opponentOnline && !waitingForUndoReply &&
            (if (sideToMove == mySide) plyCount >= 2 else plyCount >= 1)
    val canRequestDraw: Boolean get() = !status.isFinished && opponentOnline && !waitingForDrawReply
    val showStalemateDrawHint: Boolean
        get() = !status.isFinished && opponentOnline && halfMoveClock >= 25
    val formattedMyTime: String
        get() = if (activeTimeControl.totalTimeSeconds > 0) formatClock(myTotalRemainingSeconds) else formatClock(myElapsedSeconds)
    val formattedOpponentTime: String
        get() = if (activeTimeControl.totalTimeSeconds > 0) formatClock(opponentTotalRemainingSeconds) else formatClock(opponentElapsedSeconds)
    val myStepTimeBadge: String?
        get() = if (activeTimeControl.moveTimeSeconds > 0 && !status.isFinished && opponentOnline && sideToMove == mySide) {
            "步 ${currentMoveRemainingSeconds}s"
        } else null
    val opponentStepTimeBadge: String?
        get() = if (activeTimeControl.moveTimeSeconds > 0 && !status.isFinished && opponentOnline && sideToMove == opponentSide) {
            "步 ${currentMoveRemainingSeconds}s"
        } else null
    val isMyTotalTimeUrgent: Boolean
        get() = activeTimeControl.totalTimeSeconds > 0 && myTotalRemainingSeconds <= 30 && !status.isFinished
    val isOpponentTotalTimeUrgent: Boolean
        get() = activeTimeControl.totalTimeSeconds > 0 && opponentTotalRemainingSeconds <= 30 && !status.isFinished
    val isStepTimeUrgent: Boolean
        get() = activeTimeControl.moveTimeSeconds > 0 && currentMoveRemainingSeconds <= 10 && !status.isFinished
    val turnStatusText: String
        get() = when (val st = status) {
            is GameStatus.Finished -> if (st.winner != null) "${st.winner.displayName}获胜（${st.reason.title}）" else st.reason.title
            is GameStatus.Check -> "${st.side.displayName}被将军，请应将"
            GameStatus.Playing -> if (!opponentOnline) "对方已离开房间" else "轮到${sideToMove.displayName}走子"
        }
}

class OnlineGameController(
    private val ratingStore: RatingStore,
    private val soundHaptic: SoundHapticManager
) {
    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.Main.immediate)
    private val client = OnlineChessClient { event -> handleEvent(event) }

    private var board = XiangqiBoard()
    private var isHostCreator = true
    private var isOnlineSectionActive = false
    private var pendingUndoRequesterSide: PieceColor? = null
    private var reconnectJob: Job? = null
    private var reconnectAttempt = 0
    private var timerJob: Job? = null
    private var checkBannerJob: Job? = null
    private var checkmateRevealJob: Job? = null
    private var captureEffectJob: Job? = null
    private var toastJob: Job? = null

    var onNavigateToWaitingRoom: (() -> Unit)? = null
    var onNavigateToOnlineGame: (() -> Unit)? = null

    private val _uiState = MutableStateFlow(OnlineGameUiState())
    val uiState: StateFlow<OnlineGameUiState> = _uiState.asStateFlow()

    fun selectTotalTime(seconds: Int) {
        val current = _uiState.value
        _uiState.value = current.copy(
            selectedTimeControl = current.selectedTimeControl.copy(totalTimeSeconds = seconds.coerceAtLeast(0))
        )
    }

    fun selectMoveTime(seconds: Int) {
        val current = _uiState.value
        _uiState.value = current.copy(
            selectedTimeControl = current.selectedTimeControl.copy(moveTimeSeconds = seconds.coerceAtLeast(0))
        )
    }

    fun ensureConnected() {
        isOnlineSectionActive = true
        if (_uiState.value.connectionState != OnlineConnectionState.DISCONNECTED) return
        reconnectJob?.cancel()
        reconnectJob = null
        _uiState.value = _uiState.value.copy(
            connectionState = OnlineConnectionState.CONNECTING,
            lobbyErrorMessage = null
        )
        client.connect()
    }

    fun reconnect() {
        isOnlineSectionActive = true
        reconnectJob?.cancel()
        reconnectJob = null
        reconnectAttempt = 0
        client.disconnect()
        _uiState.value = _uiState.value.copy(
            connectionState = OnlineConnectionState.CONNECTING,
            lobbyErrorMessage = null
        )
        client.connect()
    }

    /**
     * 从后台/锁屏返回前台时检查连接状态并触发断线重连（等待页房主重连后自动恢复原房号）
     */
    fun handleAppResumed() {
        val state = _uiState.value
        if (!isOnlineSectionActive && !state.isWaitingForOpponent && !state.isInActiveMatch) return
        when (state.connectionState) {
            OnlineConnectionState.DISCONNECTED -> {
                reconnectJob?.cancel()
                reconnectJob = null
                reconnectAttempt = 0
                ensureConnected()
            }
            OnlineConnectionState.CONNECTED -> {
                client.verifyConnection()
            }
            OnlineConnectionState.CONNECTING -> Unit
        }
    }

    fun createRoom() {
        val state = _uiState.value
        if (state.connectionState != OnlineConnectionState.CONNECTED) {
            ensureConnected()
            _uiState.value = _uiState.value.copy(lobbyErrorMessage = "正在连接对战服务，请稍候重试")
            return
        }
        val nick = ratingStore.state.value.displayNickname
        val tc = state.selectedTimeControl
        isHostCreator = true
        _uiState.value = state.copy(
            lobbyErrorMessage = null,
            mySide = PieceColor.RED,
            roomCode = "",
            redName = nick,
            blackName = "好友",
            activeTimeControl = tc,
            isSubmittingRoomAction = true
        )
        client.createRoom(
            playerName = nick,
            totalTimeSeconds = tc.totalTimeSeconds,
            moveTimeSeconds = tc.moveTimeSeconds
        )
    }

    fun joinRoom(code: String) {
        val cleaned = code.trim()
        if (cleaned.length != 4 || !cleaned.all { it.isDigit() }) {
            _uiState.value = _uiState.value.copy(lobbyErrorMessage = "请输入 4 位数字房间号")
            return
        }
        val state = _uiState.value
        if (state.connectionState != OnlineConnectionState.CONNECTED) {
            ensureConnected()
            _uiState.value = _uiState.value.copy(lobbyErrorMessage = "正在连接对战服务，请稍候重试")
            return
        }
        val nick = ratingStore.state.value.displayNickname
        isHostCreator = false
        _uiState.value = state.copy(
            lobbyErrorMessage = null,
            mySide = PieceColor.BLACK,
            roomCode = cleaned,
            blackName = nick,
            activeTimeControl = OnlineTimeControl(totalTimeSeconds = 0, moveTimeSeconds = 0),
            isSubmittingRoomAction = true
        )
        client.joinRoom(cleaned, nick)
    }

    fun cancelWaitingAndLeave() {
        reconnectJob?.cancel()
        reconnectJob = null
        reconnectAttempt = 0
        timerJob?.cancel()
        checkBannerJob?.cancel()
        checkmateRevealJob?.cancel()
        captureEffectJob?.cancel()
        val prev = _uiState.value
        val shouldNotifyServer = prev.isWaitingForOpponent
        val keepConnectionState = prev.connectionState
        _uiState.value = OnlineGameUiState(
            connectionState = keepConnectionState,
            selectedTimeControl = prev.selectedTimeControl
        )
        if (shouldNotifyServer && keepConnectionState == OnlineConnectionState.CONNECTED) {
            // 主动取消等待或离开等待页：通知服务端立即销毁房间，并保持大厅连接畅通
            client.cancelRoom()
        } else if (keepConnectionState == OnlineConnectionState.DISCONNECTED && isOnlineSectionActive) {
            ensureConnected()
        }
    }

    fun leaveMatchToLobby() {
        reconnectJob?.cancel()
        reconnectJob = null
        reconnectAttempt = 0
        timerJob?.cancel()
        checkBannerJob?.cancel()
        checkmateRevealJob?.cancel()
        captureEffectJob?.cancel()
        val prevTimeControl = _uiState.value.selectedTimeControl
        client.disconnect()
        _uiState.value = OnlineGameUiState(
            connectionState = OnlineConnectionState.DISCONNECTED,
            selectedTimeControl = prevTimeControl
        )
        ensureConnected()
    }

    fun disconnectCompletely() {
        isOnlineSectionActive = false
        reconnectJob?.cancel()
        reconnectJob = null
        reconnectAttempt = 0
        val prev = _uiState.value
        if (prev.isWaitingForOpponent && prev.connectionState == OnlineConnectionState.CONNECTED) {
            client.cancelRoom()
        }
        timerJob?.cancel()
        checkBannerJob?.cancel()
        checkmateRevealJob?.cancel()
        captureEffectJob?.cancel()
        client.disconnect()
        _uiState.value = OnlineGameUiState(
            connectionState = OnlineConnectionState.DISCONNECTED,
            selectedTimeControl = prev.selectedTimeControl
        )
    }

    fun dismissSettlement() {
        _uiState.value = _uiState.value.copy(showSettlementModal = false)
    }

    fun reopenSettlement() {
        if (_uiState.value.settlement != null) {
            _uiState.value = _uiState.value.copy(showSettlementModal = true)
        }
    }

    fun handleTap(pos: BoardPos) {
        val state = _uiState.value
        if (!state.isMyTurn || !pos.isValid) return

        val selected = state.selectedPos
        if (selected != null && state.legalTargets.contains(pos)) {
            val move = XiangqiRules.validateMove(selected, pos, board)
            if (move != null) {
                commitLocalMove(move)
                return
            }
        }
        val piece = board.pieceAt(pos)
        if (piece != null && piece.color == state.mySide) {
            selectPiece(pos)
            return
        }
        clearSelection()
    }

    fun selectPiece(pos: BoardPos) {
        val state = _uiState.value
        if (!state.isMyTurn) return
        val piece = board.pieceAt(pos) ?: return
        if (piece.color != state.mySide) return
        val targets = XiangqiRules.legalMovesFrom(pos, board).map { it.to }.toSet()
        _uiState.value = state.copy(selectedPos = pos, legalTargets = targets)
        playEffect(SoundHapticManager.Effect.SELECT)
    }

    fun attemptDragMove(from: BoardPos, to: BoardPos): Boolean {
        val state = _uiState.value
        if (!state.isMyTurn || from == to) return false
        val move = XiangqiRules.validateMove(from, to, board) ?: return false
        commitLocalMove(move)
        return true
    }

    fun clearSelection() {
        _uiState.value = _uiState.value.copy(selectedPos = null, legalTargets = emptySet())
    }

    fun requestUndo() {
        val state = _uiState.value
        if (!state.canRequestUndo) return
        pendingUndoRequesterSide = state.mySide
        _uiState.value = state.copy(waitingForUndoReply = true)
        client.sendUndoRequest()
        showToast("已发送悔棋请求，等待对方回复...")
    }

    fun respondToUndo(accepted: Boolean) {
        _uiState.value = _uiState.value.copy(incomingRequest = null)
        client.sendUndoResponse(accepted)
        if (accepted) {
            applyAgreedUndo(pendingUndoRequesterSide ?: _uiState.value.opponentSide)
            showToast("已同意对方悔棋")
        }
        pendingUndoRequesterSide = null
    }

    fun requestDraw() {
        val state = _uiState.value
        if (!state.canRequestDraw) return
        _uiState.value = state.copy(waitingForDrawReply = true)
        client.sendDrawRequest()
        showToast("已发送求和请求，等待对方回复...")
    }

    fun respondToDraw(accepted: Boolean) {
        _uiState.value = _uiState.value.copy(incomingRequest = null)
        client.sendDrawResponse(accepted)
        if (accepted) {
            finishMatch(winner = null, reason = GameEndReason.AGREED_DRAW)
        }
    }

    fun resign() {
        val state = _uiState.value
        if (state.status.isFinished) return
        client.sendResign()
        finishMatch(winner = state.opponentSide, reason = GameEndReason.RESIGNATION)
    }

    fun requestRematch() {
        val state = _uiState.value
        if (!state.opponentOnline) {
            showToast("对方已离开房间，无法再来一局")
            return
        }
        if (state.incomingRequest == OnlineIncomingRequest.REMATCH) {
            respondToRematch(true)
            return
        }
        _uiState.value = state.copy(waitingForRematchReply = true)
        client.sendRematchRequest()
        showToast("已邀请对方再来一局，等待确认...")
    }

    fun respondToRematch(accepted: Boolean) {
        _uiState.value = _uiState.value.copy(incomingRequest = null)
        if (accepted) {
            client.sendRematchAccept()
            resetBoardForNewRound()
        }
    }

    fun dispose() {
        reconnectJob?.cancel()
        val prev = _uiState.value
        if (prev.isWaitingForOpponent && prev.connectionState == OnlineConnectionState.CONNECTED) {
            client.cancelRoom()
        }
        client.disconnect()
        scope.cancel()
    }

    private fun handleEvent(event: OnlineServerEvent) {
        val state = _uiState.value
        when (event) {
            OnlineServerEvent.Connected -> {
                reconnectJob?.cancel()
                reconnectJob = null
                reconnectAttempt = 0
                _uiState.value = state.copy(
                    connectionState = OnlineConnectionState.CONNECTED,
                    lobbyErrorMessage = null
                )
                // 等待好友加入页（房主）断线重连成功后，自动携带原 4 位房号与局时/步时恢复/认领原房间（3 分钟保活）
                if (state.isWaitingForOpponent && isHostCreator && state.roomCode.length == 4) {
                    client.createRoom(
                        playerName = ratingStore.state.value.displayNickname,
                        roomCode = state.roomCode,
                        totalTimeSeconds = state.activeTimeControl.totalTimeSeconds,
                        moveTimeSeconds = state.activeTimeControl.moveTimeSeconds
                    )
                }
            }
            is OnlineServerEvent.Disconnected -> {
                _uiState.value = state.copy(
                    connectionState = OnlineConnectionState.DISCONNECTED,
                    isSubmittingRoomAction = false
                )
                if (state.isInActiveMatch && !state.status.isFinished) {
                    showToast("网络连接已断开")
                }
                if (state.isWaitingForOpponent) {
                    scheduleWaitingReconnect()
                }
            }
            is OnlineServerEvent.RoomCreated -> {
                val wasWaiting = state.isWaitingForOpponent
                val syncedTc = mergeTimeControl(state.activeTimeControl, event.totalTimeSeconds, event.moveTimeSeconds)
                _uiState.value = state.copy(
                    isSubmittingRoomAction = false,
                    roomCode = event.room,
                    mySide = PieceColor.RED,
                    activeTimeControl = syncedTc,
                    isWaitingForOpponent = true
                )
                if (!wasWaiting) {
                    onNavigateToWaitingRoom?.invoke()
                }
            }
            is OnlineServerEvent.RoomJoined -> {
                val syncedTc = mergeTimeControl(state.activeTimeControl, event.totalTimeSeconds, event.moveTimeSeconds)
                _uiState.value = state.copy(
                    roomCode = event.room?.takeIf { it.isNotEmpty() } ?: state.roomCode,
                    activeTimeControl = syncedTc
                )
            }
            is OnlineServerEvent.OpponentJoined -> {
                val updated = if (!event.name.isNullOrEmpty()) {
                    if (state.mySide == PieceColor.RED) state.copy(blackName = event.name, opponentOnline = true)
                    else state.copy(redName = event.name, opponentOnline = true)
                } else {
                    state.copy(opponentOnline = true)
                }
                _uiState.value = updated
            }
            is OnlineServerEvent.GameStart -> {
                reconnectJob?.cancel()
                reconnectJob = null
                reconnectAttempt = 0
                val side = event.assignedSide ?: if (isHostCreator) PieceColor.RED else PieceColor.BLACK
                val nick = ratingStore.state.value.displayNickname
                val rName = event.redName.ifEmpty { if (side == PieceColor.RED) nick else "红方" }
                val bName = event.blackName.ifEmpty { if (side == PieceColor.BLACK) nick else "黑方" }
                val syncedTc = mergeTimeControl(state.activeTimeControl, event.totalTimeSeconds, event.moveTimeSeconds)
                val wasActive = state.isInActiveMatch
                _uiState.value = state.copy(
                    isSubmittingRoomAction = false,
                    roomCode = event.room ?: state.roomCode,
                    mySide = side,
                    redName = rName,
                    blackName = bName,
                    activeTimeControl = syncedTc,
                    opponentOnline = true,
                    isWaitingForOpponent = false,
                    isInActiveMatch = true
                )
                resetBoardForNewRound()
                if (!wasActive) {
                    onNavigateToOnlineGame?.invoke()
                }
            }
            is OnlineServerEvent.RemoteMove -> {
                if (!state.isInActiveMatch || state.status.isFinished) return
                if (board.sideToMove != state.opponentSide) return
                val legal = XiangqiRules.validateMove(event.from, event.to, board) ?: return
                applyMoveToBoard(legal)
            }
            OnlineServerEvent.UndoRequest -> {
                if (!state.isInActiveMatch || state.status.isFinished) return
                pendingUndoRequesterSide = state.opponentSide
                _uiState.value = state.copy(incomingRequest = OnlineIncomingRequest.UNDO)
            }
            is OnlineServerEvent.UndoResponse -> {
                _uiState.value = state.copy(waitingForUndoReply = false)
                if (event.accepted) {
                    applyAgreedUndo(pendingUndoRequesterSide ?: state.mySide)
                    showToast("对方已同意悔棋")
                } else {
                    showToast("对方拒绝了悔棋请求")
                }
                pendingUndoRequesterSide = null
            }
            OnlineServerEvent.DrawRequest -> {
                if (!state.isInActiveMatch || state.status.isFinished) return
                _uiState.value = state.copy(incomingRequest = OnlineIncomingRequest.DRAW)
            }
            is OnlineServerEvent.DrawResponse -> {
                _uiState.value = state.copy(waitingForDrawReply = false)
                if (event.accepted) {
                    finishMatch(winner = null, reason = GameEndReason.AGREED_DRAW)
                } else {
                    showToast("对方拒绝了求和请求")
                }
            }
            OnlineServerEvent.OpponentResigned -> {
                if (!state.isInActiveMatch || state.status.isFinished) return
                finishMatch(winner = state.mySide, reason = GameEndReason.RESIGNATION)
            }
            is OnlineServerEvent.OpponentTimeout -> {
                if (!state.isInActiveMatch || state.status.isFinished) return
                val loser = event.loserSide ?: state.opponentSide
                finishMatch(winner = loser.opposite, reason = GameEndReason.TIMEOUT)
            }
            OnlineServerEvent.RematchRequest -> {
                if (!state.isInActiveMatch) return
                if (state.waitingForRematchReply) {
                    client.sendRematchAccept()
                    resetBoardForNewRound()
                } else {
                    _uiState.value = state.copy(incomingRequest = OnlineIncomingRequest.REMATCH)
                }
            }
            OnlineServerEvent.RematchAccept -> {
                if (!state.isInActiveMatch) return
                resetBoardForNewRound()
            }
            OnlineServerEvent.OpponentLeft -> {
                _uiState.value = state.copy(
                    opponentOnline = false,
                    waitingForUndoReply = false,
                    waitingForDrawReply = false,
                    waitingForRematchReply = false,
                    incomingRequest = null
                )
                if (state.isInActiveMatch && !state.status.isFinished) {
                    finishMatch(winner = state.mySide, reason = GameEndReason.OPPONENT_LEFT)
                } else {
                    showToast("对方已离开房间")
                }
            }
            is OnlineServerEvent.ServerError -> {
                _uiState.value = state.copy(
                    isSubmittingRoomAction = false,
                    lobbyErrorMessage = event.message
                )
                showToast(event.message)
            }
        }
    }

    private fun mergeTimeControl(
        current: OnlineTimeControl,
        totalTimeSeconds: Int?,
        moveTimeSeconds: Int?
    ): OnlineTimeControl = OnlineTimeControl(
        totalTimeSeconds = (totalTimeSeconds ?: current.totalTimeSeconds).coerceAtLeast(0),
        moveTimeSeconds = (moveTimeSeconds ?: current.moveTimeSeconds).coerceAtLeast(0)
    )

    private fun commitLocalMove(move: ChessMove) {
        applyMoveToBoard(move)
        client.sendMove(move.from, move.to)
    }

    private fun applyMoveToBoard(move: ChessMove) {
        val attacker = board.pieceAt(move.from)
        val captured = move.capturedPiece ?: board.pieceAt(move.to)
        board.makeMove(move)
        val nextStatus = XiangqiRules.evaluateStatus(board)
        val currentState = _uiState.value
        _uiState.value = currentState.copy(
            squares = board.squares.toList(),
            sideToMove = board.sideToMove,
            status = nextStatus,
            selectedPos = null,
            legalTargets = emptySet(),
            lastMove = move,
            plyCount = board.plyCount,
            halfMoveClock = board.halfMoveClock,
            // 走子后重置步时，局时暂停在剩余值
            currentMoveRemainingSeconds = currentState.activeTimeControl.moveTimeSeconds
        )
        if (captured != null && attacker != null) {
            triggerCaptureEffect(move.from, move.to, attacker, captured)
        }
        when (nextStatus) {
            is GameStatus.Finished -> {
                if (captured != null) playEffect(SoundHapticManager.Effect.CAPTURE)
                finishMatch(nextStatus.winner, nextStatus.reason)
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

    private fun applyAgreedUndo(requesterSide: PieceColor) {
        captureEffectJob?.cancel()
        val plies = if (board.sideToMove == requesterSide) minOf(2, board.plyCount) else minOf(1, board.plyCount)
        repeat(plies) { board.unmakeLastMove() }
        val st = XiangqiRules.evaluateStatus(board)
        val currentState = _uiState.value
        _uiState.value = currentState.copy(
            squares = board.squares.toList(),
            sideToMove = board.sideToMove,
            status = st,
            selectedPos = null,
            legalTargets = emptySet(),
            lastMove = board.lastMove,
            activeCaptureEffect = null,
            plyCount = board.plyCount,
            halfMoveClock = board.halfMoveClock,
            currentMoveRemainingSeconds = currentState.activeTimeControl.moveTimeSeconds
        )
        playEffect(SoundHapticManager.Effect.SELECT)
    }

    private fun resetBoardForNewRound() {
        checkBannerJob?.cancel()
        checkmateRevealJob?.cancel()
        captureEffectJob?.cancel()
        board = XiangqiBoard()
        pendingUndoRequesterSide = null
        val tc = _uiState.value.activeTimeControl
        _uiState.value = _uiState.value.copy(
            squares = board.squares.toList(),
            sideToMove = board.sideToMove,
            status = GameStatus.Playing,
            selectedPos = null,
            legalTargets = emptySet(),
            lastMove = null,
            plyCount = 0,
            halfMoveClock = 0,
            totalElapsedSeconds = 0,
            myElapsedSeconds = 0,
            opponentElapsedSeconds = 0,
            myTotalRemainingSeconds = tc.totalTimeSeconds,
            opponentTotalRemainingSeconds = tc.totalTimeSeconds,
            currentMoveRemainingSeconds = tc.moveTimeSeconds,
            incomingRequest = null,
            settlement = null,
            showSettlementModal = false,
            showCheckBanner = false,
            showCheckmateBanner = false,
            checkmateSubtitle = "",
            activeCaptureEffect = null,
            waitingForUndoReply = false,
            waitingForDrawReply = false,
            waitingForRematchReply = false
        )
        startClock()
    }

    private fun finishMatch(winner: PieceColor?, reason: GameEndReason) {
        timerJob?.cancel()
        checkBannerJob?.cancel()
        val st = _uiState.value
        val rounds = ((board.plyCount + 1) / 2).coerceAtLeast(1)
        val summary = OnlineSettlementSummary(
            roomCode = st.roomCode,
            winner = winner,
            mySide = st.mySide,
            redName = st.redName,
            blackName = st.blackName,
            reason = reason,
            totalRounds = rounds,
            durationSeconds = st.totalElapsedSeconds
        )
        val resultEffect = if (summary.playerResult == PlayerMatchResult.WIN) SoundHapticManager.Effect.VICTORY else SoundHapticManager.Effect.DEFEAT

        if (reason == GameEndReason.CHECKMATE || reason == GameEndReason.STALEMATE) {
            val subtitle = if (winner != null) {
                if (reason == GameEndReason.STALEMATE) "${winner.displayName}胜 · 困毙" else "${winner.displayName}绝杀获胜"
            } else {
                reason.title
            }
            _uiState.value = st.copy(
                status = GameStatus.Finished(winner, reason),
                incomingRequest = null,
                waitingForUndoReply = false,
                waitingForDrawReply = false,
                showCheckBanner = false,
                showCheckmateBanner = true,
                checkmateSubtitle = subtitle,
                showSettlementModal = false,
                settlement = summary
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
            _uiState.value = st.copy(
                status = GameStatus.Finished(winner, reason),
                incomingRequest = null,
                waitingForUndoReply = false,
                waitingForDrawReply = false,
                showCheckBanner = false,
                showCheckmateBanner = false,
                showSettlementModal = true,
                settlement = summary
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

    private fun showToast(msg: String) {
        toastJob?.cancel()
        _uiState.value = _uiState.value.copy(toastMessage = msg)
        toastJob = scope.launch {
            delay(2600L)
            _uiState.value = _uiState.value.copy(toastMessage = null)
        }
    }

    private fun scheduleWaitingReconnect() {
        if (!_uiState.value.isWaitingForOpponent) return
        reconnectJob?.cancel()
        val delayMs = when (reconnectAttempt) {
            0 -> 1_000L
            1 -> 2_000L
            2 -> 3_000L
            else -> 5_000L
        }
        reconnectAttempt += 1
        reconnectJob = scope.launch {
            delay(delayMs)
            val current = _uiState.value
            if (current.isWaitingForOpponent && current.connectionState == OnlineConnectionState.DISCONNECTED) {
                ensureConnected()
            }
        }
    }

    private fun startClock() {
        timerJob?.cancel()
        timerJob = scope.launch {
            while (isActive) {
                delay(1000L)
                val st = _uiState.value
                if (st.status.isFinished || !st.opponentOnline) break
                val activeSide = st.sideToMove
                val isMine = activeSide == st.mySide
                val tc = st.activeTimeControl

                val nextMyTotal = if (isMine && tc.totalTimeSeconds > 0) {
                    (st.myTotalRemainingSeconds - 1).coerceAtLeast(0)
                } else st.myTotalRemainingSeconds
                val nextOppTotal = if (!isMine && tc.totalTimeSeconds > 0) {
                    (st.opponentTotalRemainingSeconds - 1).coerceAtLeast(0)
                } else st.opponentTotalRemainingSeconds
                val nextMoveRem = if (tc.moveTimeSeconds > 0) {
                    (st.currentMoveRemainingSeconds - 1).coerceAtLeast(0)
                } else st.currentMoveRemainingSeconds

                val totalExpired = (isMine && tc.totalTimeSeconds > 0 && nextMyTotal == 0) ||
                    (!isMine && tc.totalTimeSeconds > 0 && nextOppTotal == 0)
                val moveExpired = tc.moveTimeSeconds > 0 && nextMoveRem == 0

                _uiState.value = st.copy(
                    totalElapsedSeconds = st.totalElapsedSeconds + 1,
                    myElapsedSeconds = if (isMine) st.myElapsedSeconds + 1 else st.myElapsedSeconds,
                    opponentElapsedSeconds = if (!isMine) st.opponentElapsedSeconds + 1 else st.opponentElapsedSeconds,
                    myTotalRemainingSeconds = nextMyTotal,
                    opponentTotalRemainingSeconds = nextOppTotal,
                    currentMoveRemainingSeconds = nextMoveRem
                )

                if (totalExpired || moveExpired) {
                    if (isMine) {
                        client.sendTimeout()
                    }
                    finishMatch(winner = activeSide.opposite, reason = GameEndReason.TIMEOUT)
                    break
                }
            }
        }
    }

    private fun playEffect(effect: SoundHapticManager.Effect) {
        val profile = ratingStore.state.value
        soundHaptic.play(effect, profile.soundEnabled, profile.hapticsEnabled)
    }
}
