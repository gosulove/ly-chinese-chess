import Foundation
import SwiftUI
import Combine

/// 好友切磋收到的交互请求类型
public enum OnlineIncomingRequest: Equatable, Identifiable, Sendable {
    case undo
    case draw
    case rematch

    public var id: String {
        switch self {
        case .undo:    return "undo"
        case .draw:    return "draw"
        case .rematch: return "rematch"
        }
    }
}

/// 好友切磋结算摘要（不计入 Elo）
public struct OnlineSettlementSummary: Equatable, Sendable {
    public let roomCode: String
    public let winner: PieceColor?
    public let mySide: PieceColor
    public let redName: String
    public let blackName: String
    public let reason: GameEndReason
    public let totalRounds: Int
    public let durationSeconds: Int

    public var playerResult: PlayerMatchResult {
        guard let winner else { return .draw }
        return (winner == mySide) ? .win : .loss
    }
}

/// 好友切磋联机协调器（统一管理大厅、等待页、实时对局、悔棋/求和/重开弹窗）
@MainActor
public final class OnlineGameViewModel: ObservableObject {
    @Published public private(set) var connectionState: OnlineConnectionState = .disconnected
    @Published public private(set) var roomCode: String = ""
    @Published public private(set) var isWaitingForOpponent: Bool = false
    @Published public private(set) var isInActiveMatch: Bool = false
    @Published public private(set) var opponentOnline: Bool = false

    @Published public private(set) var mySide: PieceColor = .red
    @Published public private(set) var redName: String = "红方"
    @Published public private(set) var blackName: String = "黑方"

    @Published public private(set) var board: XiangqiBoard = XiangqiBoard()
    @Published public private(set) var status: GameStatus = .playing
    @Published public private(set) var selectedPosition: BoardPosition?
    @Published public private(set) var legalTargets: Set<BoardPosition> = []
    @Published public private(set) var lastMove: ChessMove?

    @Published public private(set) var totalElapsedSeconds: Int = 0
    @Published public private(set) var myElapsedSeconds: Int = 0
    @Published public private(set) var opponentElapsedSeconds: Int = 0

    @Published public var incomingRequest: OnlineIncomingRequest?
    @Published public var settlement: OnlineSettlementSummary?
    @Published public var showSettlementOverlay: Bool = false
    @Published public var showCheckBanner: Bool = false
    @Published public var showCheckmateBanner: Bool = false
    @Published public private(set) var checkmateSubtitle: String = ""
    @Published public private(set) var activeCaptureEffect: CaptureEffectEvent?
    @Published public var toastMessage: String?
    @Published public var lobbyErrorMessage: String?
    @Published public private(set) var waitingForUndoReply: Bool = false
    @Published public private(set) var waitingForDrawReply: Bool = false
    @Published public private(set) var waitingForRematchReply: Bool = false
    @Published public private(set) var isSubmittingRoomAction: Bool = false

    public var onNavigateToWaitingRoom: (() -> Void)?
    public var onNavigateToOnlineGame: (() -> Void)?

    public let ratingStore: RatingStore

    private let client = OnlineChessClient()
    private var pendingUndoRequesterSide: PieceColor?
    private var isHostCreator: Bool = true
    private var isOnlineSectionActive: Bool = false
    private var reconnectTask: Task<Void, Never>?
    private var reconnectAttempt: Int = 0
    private var timerTask: Task<Void, Never>?
    private var checkBannerTask: Task<Void, Never>?
    private var checkmateRevealTask: Task<Void, Never>?
    private var captureEffectTask: Task<Void, Never>?
    private var toastTask: Task<Void, Never>?

    public init(ratingStore: RatingStore) {
        self.ratingStore = ratingStore
        client.onEvent = { [weak self] event in
            self?.handleServerEvent(event)
        }
    }

    deinit {
        reconnectTask?.cancel()
        timerTask?.cancel()
        checkBannerTask?.cancel()
        checkmateRevealTask?.cancel()
        captureEffectTask?.cancel()
        toastTask?.cancel()
    }

    // MARK: - 计算属性

    public var opponentSide: PieceColor { mySide.opposite }

    public var myDisplayName: String {
        mySide == .red ? redName : blackName
    }

    public var opponentDisplayName: String {
        mySide == .red ? blackName : redName
    }

    public var isMyTurn: Bool {
        !status.isFinished && board.sideToMove == mySide && opponentOnline && connectionState == .connected
    }

    public var canRequestUndo: Bool {
        guard !status.isFinished && opponentOnline && !waitingForUndoReply else { return false }
        if board.sideToMove == mySide {
            return board.plyCount >= 2
        } else {
            return board.plyCount >= 1
        }
    }

    public var canRequestDraw: Bool {
        !status.isFinished && opponentOnline && !waitingForDrawReply
    }

    public var turnStatusText: String {
        if case .finished(let winner, let reason) = status {
            if let winner {
                return "\(winner.displayName)获胜（\(reason.title)）"
            }
            return reason.title
        }
        if !opponentOnline {
            return "对方已离开房间"
        }
        if case .check(let side) = status {
            return "\(side.displayName)被将军，请应将"
        }
        return "轮到\(board.sideToMove.displayName)走子"
    }

    public var formattedMyTime: String { GameViewModel.formatClock(myElapsedSeconds) }
    public var formattedOpponentTime: String { GameViewModel.formatClock(opponentElapsedSeconds) }
    public var formattedTotalTime: String { GameViewModel.formatClock(totalElapsedSeconds) }

    // MARK: - 连接与房间管理

    public func ensureConnected() {
        isOnlineSectionActive = true
        guard connectionState == .disconnected else { return }
        reconnectTask?.cancel()
        reconnectTask = nil
        lobbyErrorMessage = nil
        connectionState = .connecting
        client.connect()
    }

    public func reconnect() {
        isOnlineSectionActive = true
        reconnectTask?.cancel()
        reconnectTask = nil
        reconnectAttempt = 0
        client.disconnect()
        connectionState = .connecting
        lobbyErrorMessage = nil
        client.connect()
    }

    /// 从后台/锁屏返回前台时，检查连接状态并触发断线重连（等待页房主重连后自动认领原房号）
    public func handleAppDidBecomeActive() {
        guard isOnlineSectionActive || isWaitingForOpponent || isInActiveMatch else { return }
        switch connectionState {
        case .disconnected:
            reconnectTask?.cancel()
            reconnectTask = nil
            reconnectAttempt = 0
            ensureConnected()
        case .connected:
            client.verifyConnection()
        case .connecting:
            break
        }
    }

    public func createRoom() {
        lobbyErrorMessage = nil
        if connectionState != .connected {
            ensureConnected()
            lobbyErrorMessage = "正在连接对战服务，请稍候重试"
            return
        }
        isHostCreator = true
        mySide = .red
        roomCode = ""
        redName = ratingStore.displayNickname
        blackName = "好友"
        isSubmittingRoomAction = true
        client.createRoom(playerName: ratingStore.displayNickname)
    }

    public func joinRoom(code: String) {
        let cleaned = code.trimmingCharacters(in: .whitespacesAndNewlines)
        guard cleaned.count == 4, cleaned.allSatisfy(\.isNumber) else {
            lobbyErrorMessage = "请输入 4 位数字房间号"
            return
        }
        lobbyErrorMessage = nil
        if connectionState != .connected {
            ensureConnected()
            lobbyErrorMessage = "正在连接对战服务，请稍候重试"
            return
        }
        isHostCreator = false
        mySide = .black
        roomCode = cleaned
        blackName = ratingStore.displayNickname
        isSubmittingRoomAction = true
        client.joinRoom(roomCode: cleaned, playerName: ratingStore.displayNickname)
    }

    public func cancelWaitingAndLeave() {
        reconnectTask?.cancel()
        reconnectTask = nil
        reconnectAttempt = 0
        let shouldNotifyServer = isWaitingForOpponent
        isWaitingForOpponent = false
        isInActiveMatch = false
        isSubmittingRoomAction = false
        roomCode = ""
        if shouldNotifyServer && connectionState == .connected {
            // 主动取消等待或离开等待页：通知服务端立即销毁房间，并保持大厅连接畅通
            client.cancelRoom()
        } else if connectionState == .disconnected && isOnlineSectionActive {
            ensureConnected()
        }
    }

    public func leaveMatchToLobby() {
        reconnectTask?.cancel()
        reconnectTask = nil
        reconnectAttempt = 0
        timerTask?.cancel()
        checkBannerTask?.cancel()
        checkmateRevealTask?.cancel()
        captureEffectTask?.cancel()
        isWaitingForOpponent = false
        isInActiveMatch = false
        opponentOnline = false
        incomingRequest = nil
        settlement = nil
        showSettlementOverlay = false
        showCheckBanner = false
        showCheckmateBanner = false
        checkmateSubtitle = ""
        activeCaptureEffect = nil
        waitingForUndoReply = false
        waitingForDrawReply = false
        waitingForRematchReply = false
        roomCode = ""
        client.disconnect()
        connectionState = .disconnected
        ensureConnected()
    }

    public func disconnectCompletely() {
        isOnlineSectionActive = false
        reconnectTask?.cancel()
        reconnectTask = nil
        reconnectAttempt = 0
        if isWaitingForOpponent && connectionState == .connected {
            client.cancelRoom()
        }
        timerTask?.cancel()
        checkBannerTask?.cancel()
        checkmateRevealTask?.cancel()
        captureEffectTask?.cancel()
        isWaitingForOpponent = false
        isInActiveMatch = false
        opponentOnline = false
        incomingRequest = nil
        settlement = nil
        showSettlementOverlay = false
        showCheckBanner = false
        showCheckmateBanner = false
        checkmateSubtitle = ""
        activeCaptureEffect = nil
        roomCode = ""
        client.disconnect()
        connectionState = .disconnected
    }

    public func dismissSettlementOverlay() {
        withAnimation(.easeOut(duration: 0.2)) {
            showSettlementOverlay = false
        }
    }

    public func reopenSettlementOverlay() {
        guard settlement != nil else { return }
        withAnimation(.spring(response: 0.35, dampingFraction: 0.86)) {
            showSettlementOverlay = true
        }
    }

    // MARK: - 棋盘走子交互

    public func handleTap(at position: BoardPosition) {
        guard isMyTurn, position.isValid else { return }

        if let selected = selectedPosition, legalTargets.contains(position) {
            if let move = XiangqiRules.validateMove(from: selected, to: position, in: board) {
                commitLocalMove(move)
                return
            }
        }

        if let piece = board.piece(at: position), piece.color == mySide {
            selectPiece(at: position)
            return
        }

        clearSelection()
    }

    public func selectPiece(at position: BoardPosition) {
        guard isMyTurn,
              let piece = board.piece(at: position),
              piece.color == mySide else { return }
        selectedPosition = position
        legalTargets = Set(XiangqiRules.legalMoves(from: position, in: board).map(\.to))
        SoundHapticManager.shared.play(
            .select,
            soundEnabled: ratingStore.soundEnabled,
            hapticsEnabled: ratingStore.hapticsEnabled
        )
    }

    @discardableResult
    public func attemptDragMove(from: BoardPosition, to: BoardPosition) -> Bool {
        guard isMyTurn, from != to else { return false }
        guard let move = XiangqiRules.validateMove(from: from, to: to, in: board) else { return false }
        commitLocalMove(move)
        return true
    }

    public func clearSelection() {
        selectedPosition = nil
        legalTargets = []
    }

    // MARK: - 悔棋 / 求和 / 认输 / 再来一局

    public func requestUndo() {
        guard canRequestUndo else { return }
        waitingForUndoReply = true
        pendingUndoRequesterSide = mySide
        client.sendUndoRequest()
        showToast("已发送悔棋请求，等待对方回复...")
    }

    public func respondToUndo(accepted: Bool) {
        incomingRequest = nil
        client.sendUndoResponse(accepted: accepted)
        if accepted {
            applyAgreedUndo(requesterSide: pendingUndoRequesterSide ?? opponentSide)
            showToast("已同意对方悔棋")
        }
        pendingUndoRequesterSide = nil
    }

    public func requestDraw() {
        guard canRequestDraw else { return }
        waitingForDrawReply = true
        client.sendDrawRequest()
        showToast("已发送求和请求，等待对方回复...")
    }

    public func respondToDraw(accepted: Bool) {
        incomingRequest = nil
        client.sendDrawResponse(accepted: accepted)
        if accepted {
            finishOnlineMatch(winner: nil, reason: .agreedDraw)
        }
    }

    public func resign() {
        guard !status.isFinished else { return }
        client.sendResign()
        finishOnlineMatch(winner: opponentSide, reason: .resignation)
    }

    public func requestRematch() {
        guard opponentOnline else {
            showToast("对方已离开房间，无法再来一局")
            return
        }
        if incomingRequest == .rematch {
            respondToRematch(accepted: true)
            return
        }
        waitingForRematchReply = true
        client.sendRematchRequest()
        showToast("已邀请对方再来一局，等待确认...")
    }

    public func respondToRematch(accepted: Bool) {
        incomingRequest = nil
        if accepted {
            client.sendRematchAccept()
            resetBoardForNewOnlineRound()
        }
    }

    // MARK: - 服务端事件分发

    private func handleServerEvent(_ event: OnlineServerEvent) {
        switch event {
        case .connected:
            reconnectTask?.cancel()
            reconnectTask = nil
            reconnectAttempt = 0
            connectionState = .connected
            lobbyErrorMessage = nil
            // 在等待好友加入页（房主）断线重连成功后，自动携带原 4 位房号恢复/认领原房间（3 分钟保活）
            if isWaitingForOpponent && isHostCreator && roomCode.count == 4 {
                client.createRoom(playerName: ratingStore.displayNickname, roomCode: roomCode)
            }

        case .disconnected:
            connectionState = .disconnected
            isSubmittingRoomAction = false
            if isInActiveMatch && !status.isFinished {
                showToast("网络连接已断开")
            }
            if isWaitingForOpponent {
                scheduleWaitingReconnect()
            }

        case .roomCreated(let room):
            isSubmittingRoomAction = false
            let wasAlreadyWaiting = isWaitingForOpponent
            roomCode = room
            mySide = .red
            isWaitingForOpponent = true
            if !wasAlreadyWaiting {
                onNavigateToWaitingRoom?()
            }

        case .opponentJoined(let name):
            if let name, !name.isEmpty {
                if mySide == .red {
                    blackName = name
                } else {
                    redName = name
                }
            }
            opponentOnline = true

        case .gameStart(let room, let rName, let bName, let assignedSide):
            reconnectTask?.cancel()
            reconnectTask = nil
            reconnectAttempt = 0
            isSubmittingRoomAction = false
            if let room, !room.isEmpty {
                roomCode = room
            }
            if let assignedSide {
                mySide = assignedSide
            } else {
                mySide = isHostCreator ? .red : .black
            }
            redName = rName.isEmpty ? (mySide == .red ? ratingStore.displayNickname : "红方") : rName
            blackName = bName.isEmpty ? (mySide == .black ? ratingStore.displayNickname : "黑方") : bName
            opponentOnline = true
            let wasAlreadyInMatch = isInActiveMatch
            isWaitingForOpponent = false
            isInActiveMatch = true
            resetBoardForNewOnlineRound()
            if !wasAlreadyInMatch {
                onNavigateToOnlineGame?()
            }

        case .remoteMove(let from, let to):
            guard isInActiveMatch, !status.isFinished else { return }
            // 忽略服务端可能回显的己方已落子消息，仅应用对手回合走法
            guard board.sideToMove == opponentSide else { return }
            if let legal = XiangqiRules.validateMove(from: from, to: to, in: board) {
                applyMoveToBoard(legal)
            }

        case .undoRequest:
            guard isInActiveMatch, !status.isFinished else { return }
            pendingUndoRequesterSide = opponentSide
            incomingRequest = .undo

        case .undoResponse(let accepted):
            waitingForUndoReply = false
            if accepted {
                applyAgreedUndo(requesterSide: pendingUndoRequesterSide ?? mySide)
                showToast("对方已同意悔棋")
            } else {
                showToast("对方拒绝了悔棋请求")
            }
            pendingUndoRequesterSide = nil

        case .drawRequest:
            guard isInActiveMatch, !status.isFinished else { return }
            incomingRequest = .draw

        case .drawResponse(let accepted):
            waitingForDrawReply = false
            if accepted {
                finishOnlineMatch(winner: nil, reason: .agreedDraw)
            } else {
                showToast("对方拒绝了求和请求")
            }

        case .opponentResigned:
            guard isInActiveMatch, !status.isFinished else { return }
            finishOnlineMatch(winner: mySide, reason: .resignation)

        case .rematchRequest:
            guard isInActiveMatch else { return }
            if waitingForRematchReply {
                // 双方同时点击再来一局，直接重开
                client.sendRematchAccept()
                resetBoardForNewOnlineRound()
            } else {
                incomingRequest = .rematch
            }

        case .rematchAccept:
            guard isInActiveMatch else { return }
            resetBoardForNewOnlineRound()

        case .opponentLeft:
            opponentOnline = false
            waitingForUndoReply = false
            waitingForDrawReply = false
            waitingForRematchReply = false
            incomingRequest = nil
            if isInActiveMatch && !status.isFinished {
                finishOnlineMatch(winner: mySide, reason: .opponentLeft)
            } else {
                showToast("对方已离开房间")
            }

        case .serverError(let message):
            isSubmittingRoomAction = false
            lobbyErrorMessage = message
            showToast(message)
        }
    }

    // MARK: - 内部状态更新

    private func commitLocalMove(_ move: ChessMove) {
        applyMoveToBoard(move)
        client.sendMove(from: move.from, to: move.to)
    }

    private func applyMoveToBoard(_ move: ChessMove) {
        let captured = move.capturedPiece ?? board.piece(at: move.to)
        board.makeMove(move)
        lastMove = move
        clearSelection()
        if let captured {
            triggerCaptureEffect(at: move.to, capturedPiece: captured)
        }
        status = XiangqiRules.evaluateStatus(for: board)

        switch status {
        case .finished(let winner, let reason):
            finishOnlineMatch(winner: winner, reason: reason)

        case .check:
            SoundHapticManager.shared.play(
                .check,
                soundEnabled: ratingStore.soundEnabled,
                hapticsEnabled: ratingStore.hapticsEnabled
            )
            triggerCheckBanner()

        case .playing:
            let effect: SoundHapticManager.Effect = (captured != nil) ? .capture : .move
            SoundHapticManager.shared.play(
                effect,
                soundEnabled: ratingStore.soundEnabled,
                hapticsEnabled: ratingStore.hapticsEnabled
            )
        }
    }

    private func triggerCaptureEffect(at position: BoardPosition, capturedPiece: Piece) {
        captureEffectTask?.cancel()
        let event = CaptureEffectEvent(position: position, capturedPiece: capturedPiece)
        activeCaptureEffect = event
        captureEffectTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 380_000_000)
            guard let self, !Task.isCancelled else { return }
            if self.activeCaptureEffect?.id == event.id {
                self.activeCaptureEffect = nil
            }
        }
    }

    private func applyAgreedUndo(requesterSide: PieceColor) {
        clearSelection()
        let pliesToUndo = (board.sideToMove == requesterSide) ? min(2, board.plyCount) : min(1, board.plyCount)
        for _ in 0..<pliesToUndo {
            board.unmakeLastMove()
        }
        lastMove = board.lastMove
        status = XiangqiRules.evaluateStatus(for: board)
        SoundHapticManager.shared.play(
            .select,
            soundEnabled: ratingStore.soundEnabled,
            hapticsEnabled: ratingStore.hapticsEnabled
        )
    }

    private func resetBoardForNewOnlineRound() {
        checkBannerTask?.cancel()
        checkmateRevealTask?.cancel()
        captureEffectTask?.cancel()
        board = XiangqiBoard()
        status = .playing
        selectedPosition = nil
        legalTargets = []
        lastMove = nil
        totalElapsedSeconds = 0
        myElapsedSeconds = 0
        opponentElapsedSeconds = 0
        incomingRequest = nil
        settlement = nil
        showSettlementOverlay = false
        showCheckBanner = false
        showCheckmateBanner = false
        checkmateSubtitle = ""
        activeCaptureEffect = nil
        waitingForUndoReply = false
        waitingForDrawReply = false
        waitingForRematchReply = false
        pendingUndoRequesterSide = nil
        startClock()
    }

    private func finishOnlineMatch(winner: PieceColor?, reason: GameEndReason) {
        timerTask?.cancel()
        checkBannerTask?.cancel()
        showCheckBanner = false
        status = .finished(winner: winner, reason: reason)
        incomingRequest = nil
        waitingForUndoReply = false
        waitingForDrawReply = false

        let rounds = max(1, (board.plyCount + 1) / 2)
        let summary = OnlineSettlementSummary(
            roomCode: roomCode,
            winner: winner,
            mySide: mySide,
            redName: redName,
            blackName: blackName,
            reason: reason,
            totalRounds: rounds,
            durationSeconds: totalElapsedSeconds
        )
        settlement = summary
        let soundEffect: SoundHapticManager.Effect = (summary.playerResult == .win) ? .victory : .defeat

        // 绝杀 / 困毙：先停留 3 秒居中「绝杀」印章动效，再自动弹出结算弹窗
        if reason == .checkmate || reason == .stalemate {
            SoundHapticManager.shared.play(
                .check,
                soundEnabled: ratingStore.soundEnabled,
                hapticsEnabled: ratingStore.hapticsEnabled
            )
            checkmateSubtitle = {
                if let winner {
                    return reason == .stalemate ? "\(winner.displayName)胜 · 困毙" : "\(winner.displayName)绝杀获胜"
                }
                return reason.title
            }()
            withAnimation(.spring(response: 0.38, dampingFraction: 0.72)) {
                showCheckmateBanner = true
            }
            checkmateRevealTask?.cancel()
            checkmateRevealTask = Task { [weak self] in
                try? await Task.sleep(nanoseconds: 3_000_000_000)
                guard let self, !Task.isCancelled else { return }
                withAnimation(.easeOut(duration: 0.25)) {
                    self.showCheckmateBanner = false
                }
                SoundHapticManager.shared.play(
                    soundEffect,
                    soundEnabled: self.ratingStore.soundEnabled,
                    hapticsEnabled: self.ratingStore.hapticsEnabled
                )
                withAnimation(.spring(response: 0.35, dampingFraction: 0.86)) {
                    self.showSettlementOverlay = true
                }
            }
        } else {
            SoundHapticManager.shared.play(
                soundEffect,
                soundEnabled: ratingStore.soundEnabled,
                hapticsEnabled: ratingStore.hapticsEnabled
            )
            withAnimation(.spring(response: 0.35, dampingFraction: 0.86)) {
                showSettlementOverlay = true
            }
        }
    }

    private func triggerCheckBanner() {
        checkBannerTask?.cancel()
        withAnimation(.spring(response: 0.28, dampingFraction: 0.8)) {
            showCheckBanner = true
        }
        checkBannerTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 1_350_000_000)
            guard !Task.isCancelled else { return }
            withAnimation(.easeOut(duration: 0.25)) {
                self?.showCheckBanner = false
            }
        }
    }

    private func showToast(_ message: String) {
        toastTask?.cancel()
        withAnimation(.easeInOut(duration: 0.2)) {
            toastMessage = message
        }
        toastTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 2_600_000_000)
            guard !Task.isCancelled else { return }
            withAnimation(.easeOut(duration: 0.25)) {
                self?.toastMessage = nil
            }
        }
    }

    private func scheduleWaitingReconnect() {
        guard isWaitingForOpponent else { return }
        reconnectTask?.cancel()
        let delaySeconds: UInt64
        switch reconnectAttempt {
        case 0:  delaySeconds = 1
        case 1:  delaySeconds = 2
        case 2:  delaySeconds = 3
        default: delaySeconds = 5
        }
        reconnectAttempt += 1
        reconnectTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: delaySeconds * 1_000_000_000)
            guard !Task.isCancelled, let self else { return }
            guard self.isWaitingForOpponent, self.connectionState == .disconnected else { return }
            self.ensureConnected()
        }
    }

    private func startClock() {
        timerTask?.cancel()
        timerTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 1_000_000_000)
                guard let self, !Task.isCancelled, !self.status.isFinished else { break }
                self.totalElapsedSeconds += 1
                if self.board.sideToMove == self.mySide {
                    self.myElapsedSeconds += 1
                } else {
                    self.opponentElapsedSeconds += 1
                }
            }
        }
    }
}
