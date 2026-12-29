import Foundation
import SwiftUI
import Combine

/// 对局核心状态机（协调棋盘规则、后台 AI 异步搜索、计时器、提示、悔棋、音效与 Elo 结算）
@MainActor
public final class GameViewModel: ObservableObject {
    @Published public private(set) var board: XiangqiBoard
    @Published public private(set) var difficulty: AIDifficulty
    @Published public private(set) var playerSide: PieceColor
    @Published public private(set) var status: GameStatus
    @Published public private(set) var selectedPosition: BoardPosition?
    @Published public private(set) var legalTargets: Set<BoardPosition> = []
    @Published public private(set) var lastMove: ChessMove?
    @Published public private(set) var hintMove: ChessMove?

    @Published public private(set) var isAIThinking: Bool = false
    @Published public private(set) var isHintComputing: Bool = false
    @Published public private(set) var aiStatusLine: String = "等待走子"
    @Published public private(set) var evaluationScore: Double = 0.0

    @Published public private(set) var totalElapsedSeconds: Int = 0
    @Published public private(set) var playerElapsedSeconds: Int = 0
    @Published public private(set) var aiElapsedSeconds: Int = 0

    @Published public var showCheckBanner: Bool = false
    @Published public private(set) var checkBannerText: String = "将军！"
    @Published public var showCheckmateBanner: Bool = false
    @Published public private(set) var checkmateSubtitle: String = ""
    @Published public private(set) var activeCaptureEffect: CaptureEffectEvent?
    @Published public var toastMessage: String?
    @Published public var showSettlementOverlay: Bool = false
    @Published public private(set) var latestMatchRecord: MatchRecord?

    /// 最近一步走子的跨平台 JSON 协议报文（为第二阶段 wss://yuqk.com/ly/chess/ws 联机预留）
    @Published public private(set) var lastMoveProtocolJSON: String?

    public let ratingStore: RatingStore

    private let ai = XiangqiAI()
    private var gameId: String = UUID().uuidString
    private var aiTask: Task<Void, Never>?
    private var hintTask: Task<Void, Never>?
    private var timerTask: Task<Void, Never>?
    private var checkBannerTask: Task<Void, Never>?
    private var checkmateRevealTask: Task<Void, Never>?
    private var captureEffectTask: Task<Void, Never>?
    private var toastTask: Task<Void, Never>?
    private var hasRecordedCurrentMatch: Bool = false

    public init(
        difficulty: AIDifficulty,
        playerSide: PieceColor,
        ratingStore: RatingStore
    ) {
        self.difficulty = difficulty
        self.playerSide = playerSide
        self.ratingStore = ratingStore
        self.board = XiangqiBoard()
        self.status = .playing
        self.evaluationScore = XiangqiEvaluator.displayScoreForRed(board: self.board)
        startClock()
        if playerSide == .black {
            scheduleAIMoveIfNeeded()
        }
    }

    deinit {
        aiTask?.cancel()
        hintTask?.cancel()
        timerTask?.cancel()
        checkBannerTask?.cancel()
        checkmateRevealTask?.cancel()
        captureEffectTask?.cancel()
        toastTask?.cancel()
    }

    // MARK: - 计算属性

    public var aiSide: PieceColor { playerSide.opposite }

    public var isPlayersTurn: Bool {
        !status.isFinished && board.sideToMove == playerSide && !isAIThinking
    }

    public var hasPlayerMadeMove: Bool {
        if playerSide == .red {
            return board.plyCount >= 1
        } else {
            return board.plyCount >= 2
        }
    }

    public var canUndo: Bool {
        guard !isAIThinking && !status.isFinished else { return false }
        if playerSide == .red {
            return board.plyCount >= 2
        } else {
            return board.plyCount >= 3
        }
    }

    public var canRequestHint: Bool {
        isPlayersTurn && !isHintComputing
    }

    public var canOfferDraw: Bool {
        !status.isFinished && !isAIThinking
    }

    /// 连续 25 步无吃子时显示轻量僵持提示（不打断操作）
    public var showStalemateDrawHint: Bool {
        !status.isFinished && board.halfMoveClock >= 25
    }

    public var turnStatusText: String {
        if case .finished(let winner, let reason) = status {
            if let winner {
                return "\(winner.displayName)获胜（\(reason.title)）"
            }
            return reason.title
        }
        if isAIThinking {
            return "AI 正在思考..."
        }
        if case .check(let side) = status {
            return "\(side.displayName)被将军，请应将"
        }
        return "轮到\(board.sideToMove.displayName)走子"
    }

    public var formattedTotalTime: String {
        Self.formatClock(totalElapsedSeconds)
    }

    public var formattedPlayerTime: String {
        Self.formatClock(playerElapsedSeconds)
    }

    public var formattedEvaluationText: String {
        if abs(evaluationScore) < 0.05 {
            return "0.0"
        }
        return String(format: "%+.1f", evaluationScore)
    }

    // MARK: - 棋盘交互（点选与拖拽共用校验）

    public func handleTap(at position: BoardPosition) {
        guard isPlayersTurn, position.isValid else { return }

        // 若已选中一枚棋子，且点击位置为其合法落点 -> 执行走子
        if let selected = selectedPosition, legalTargets.contains(position) {
            if let move = XiangqiRules.validateMove(from: selected, to: position, in: board) {
                commitMove(move, byPlayer: true)
                return
            }
        }

        // 若点击了己方棋子 -> 切换选中并高亮合法落点
        if let piece = board.piece(at: position), piece.color == playerSide {
            selectPiece(at: position)
            return
        }

        // 点击空白或非法位置 -> 取消选中
        clearSelection()
    }

    public func selectPiece(at position: BoardPosition) {
        guard isPlayersTurn,
              let piece = board.piece(at: position),
              piece.color == playerSide else {
            return
        }
        selectedPosition = position
        let moves = XiangqiRules.legalMoves(from: position, in: board)
        legalTargets = Set(moves.map(\.to))
        SoundHapticManager.shared.play(
            .select,
            soundEnabled: ratingStore.soundEnabled,
            hapticsEnabled: ratingStore.hapticsEnabled
        )
    }

    /// 拖拽释放时尝试走子，返回是否成功落子
    @discardableResult
    public func attemptDragMove(from: BoardPosition, to: BoardPosition) -> Bool {
        guard isPlayersTurn, from != to else { return false }
        guard let move = XiangqiRules.validateMove(from: from, to: to, in: board) else {
            return false
        }
        commitMove(move, byPlayer: true)
        return true
    }

    public func clearSelection() {
        selectedPosition = nil
        legalTargets = []
    }

    // MARK: - 底部工具栏操作

    /// 悔棋（人机模式下一次撤销双方各一步，回到玩家回合）
    public func undoMove() {
        guard canUndo else { return }
        cancelPendingTasks()
        clearSelection()
        hintMove = nil

        // 连续撤销两步（AI 一步 + 玩家一步）
        board.unmakeLastMove()
        board.unmakeLastMove()
        lastMove = board.lastMove
        status = XiangqiRules.evaluateStatus(for: board)
        evaluationScore = XiangqiEvaluator.displayScoreForRed(board: board)
        aiStatusLine = "已悔棋 · 等待走子"

        SoundHapticManager.shared.play(
            .select,
            soundEnabled: ratingStore.soundEnabled,
            hapticsEnabled: ratingStore.hapticsEnabled
        )
    }

    /// 提示（复用引擎后台快速计算一步推荐走法并在棋盘高亮）
    public func requestHint() {
        guard canRequestHint else { return }
        hintTask?.cancel()
        isHintComputing = true
        hintMove = nil

        let snapshot = board
        hintTask = Task { [weak self] in
            guard let self else { return }
            let result = await self.ai.computeHint(for: snapshot)
            guard !Task.isCancelled else { return }
            self.isHintComputing = false
            if let move = result?.move {
                self.hintMove = move
                self.selectPiece(at: move.from)
            }
        }
    }

    /// 重新开始当前难度对局
    public func startNewGame(difficulty newDifficulty: AIDifficulty? = nil, playerSide newSide: PieceColor? = nil) {
        cancelPendingTasks()
        if let newDifficulty {
            self.difficulty = newDifficulty
        }
        if let newSide {
            self.playerSide = newSide
        }

        gameId = UUID().uuidString
        board = XiangqiBoard()
        status = .playing
        selectedPosition = nil
        legalTargets = []
        lastMove = nil
        hintMove = nil
        isAIThinking = false
        isHintComputing = false
        aiStatusLine = "等待走子"
        evaluationScore = XiangqiEvaluator.displayScoreForRed(board: board)
        totalElapsedSeconds = 0
        playerElapsedSeconds = 0
        aiElapsedSeconds = 0
        showCheckBanner = false
        showCheckmateBanner = false
        checkmateSubtitle = ""
        activeCaptureEffect = nil
        toastMessage = nil
        showSettlementOverlay = false
        latestMatchRecord = nil
        hasRecordedCurrentMatch = false
        lastMoveProtocolJSON = nil

        startClock()
        if playerSide == .black {
            scheduleAIMoveIfNeeded()
        }
    }

    /// 玩家向 AI 发起求和：评估接近 0（-0.5 ~ +0.5）且连续 15 回合以上无吃子或仅剩极少残子时 AI 自动同意
    public func offerDraw() {
        guard canOfferDraw else { return }
        let evalBalanced = abs(evaluationScore) <= 0.5
        let longNoCapture = board.halfMoveClock >= 30 // 连续 15 回合（30 步）以上无吃子
        let sparseEndgame = board.totalPieceCount <= 6 // 仅剩极少残子

        if evalBalanced && (longNoCapture || sparseEndgame) {
            cancelPendingTasks()
            clearSelection()
            hintMove = nil
            isAIThinking = false
            status = .finished(winner: nil, reason: .agreedDraw)
            finishGame(winner: nil, reason: .agreedDraw)
        } else {
            showToast("AI 拒绝求和")
        }
    }

    /// 玩家主动认输
    public func resign() {
        guard !status.isFinished else { return }
        cancelPendingTasks()
        clearSelection()
        hintMove = nil
        isAIThinking = false

        status = .finished(winner: aiSide, reason: .resignation)
        finishGame(winner: aiSide, reason: .resignation)
    }

    private func showToast(_ message: String) {
        toastTask?.cancel()
        withAnimation(.easeInOut(duration: 0.2)) {
            toastMessage = message
        }
        toastTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 2_400_000_000)
            guard !Task.isCancelled else { return }
            withAnimation(.easeOut(duration: 0.25)) {
                self?.toastMessage = nil
            }
        }
    }

    public func toggleSound() {
        ratingStore.soundEnabled.toggle()
    }

    // MARK: - 内部走子与 AI 调度

    private func commitMove(_ move: ChessMove, byPlayer: Bool) {
        let moverColor = board.sideToMove
        let attacker = board.piece(at: move.from)
        let captured = move.capturedPiece ?? board.piece(at: move.to)
        board.makeMove(move)
        lastMove = move
        clearSelection()
        hintMove = nil
        hintTask?.cancel()
        isHintComputing = false

        if let captured, let attacker {
            triggerCaptureEffect(from: move.from, to: move.to, attacker: attacker, capturedPiece: captured)
        }

        // 生成解耦 JSON 走子协议报文（供二期 WebSocket 同步复用）
        let protocolMsg = MoveProtocolMessage(
            gameId: gameId,
            moveNumber: board.plyCount,
            side: moverColor,
            move: move,
            fenAfter: board.toFEN()
        )
        lastMoveProtocolJSON = try? protocolMsg.toJSONString()

        status = XiangqiRules.evaluateStatus(for: board)
        evaluationScore = XiangqiEvaluator.displayScoreForRed(board: board)

        switch status {
        case .finished(let winner, let reason):
            if captured != nil {
                SoundHapticManager.shared.play(
                    .capture,
                    soundEnabled: ratingStore.soundEnabled,
                    hapticsEnabled: ratingStore.hapticsEnabled
                )
            }
            finishGame(winner: winner, reason: reason)
            return

        case .check:
            if captured != nil {
                SoundHapticManager.shared.play(
                    .capture,
                    soundEnabled: ratingStore.soundEnabled,
                    hapticsEnabled: ratingStore.hapticsEnabled
                )
            }
            SoundHapticManager.shared.play(
                .check,
                soundEnabled: ratingStore.soundEnabled,
                hapticsEnabled: ratingStore.hapticsEnabled
            )
            triggerCheckBanner(text: "将军！")

        case .playing:
            let effect: SoundHapticManager.Effect = (captured != nil) ? .capture : .move
            SoundHapticManager.shared.play(
                effect,
                soundEnabled: ratingStore.soundEnabled,
                hapticsEnabled: ratingStore.hapticsEnabled
            )
        }

        if byPlayer {
            scheduleAIMoveIfNeeded()
        }
    }

    private func triggerCaptureEffect(
        from fromPos: BoardPosition,
        to position: BoardPosition,
        attacker: Piece,
        capturedPiece: Piece
    ) {
        captureEffectTask?.cancel()
        let event = CaptureEffectEvent(
            fromPosition: fromPos,
            position: position,
            attackerPiece: attacker,
            capturedPiece: capturedPiece
        )
        activeCaptureEffect = event
        captureEffectTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 560_000_000)
            guard let self, !Task.isCancelled else { return }
            if self.activeCaptureEffect?.id == event.id {
                self.activeCaptureEffect = nil
            }
        }
    }

    private func scheduleAIMoveIfNeeded() {
        guard !status.isFinished, board.sideToMove == aiSide else { return }
        aiTask?.cancel()
        isAIThinking = true
        aiStatusLine = "思考中..."

        let snapshot = board
        let currentDifficulty = difficulty

        aiTask = Task { [weak self] in
            guard let self else { return }
            let startClock = CFAbsoluteTimeGetCurrent()
            let result = await self.ai.findBestMove(
                for: snapshot,
                difficulty: currentDifficulty,
                onProgress: { [weak self] depth, elapsed in
                    Task { @MainActor [weak self] in
                        guard let self, self.isAIThinking else { return }
                        self.aiStatusLine = String(format: "思考中 · 深度 %d 层 · %.1fs", depth, elapsed)
                    }
                }
            )

            // 保持自然节奏，避免开局库或浅搜索过快跳变
            let minimumVisualDelay: Double
            switch currentDifficulty {
            case .easy:   minimumVisualDelay = 0.14
            case .medium: minimumVisualDelay = 0.28
            case .hard:   minimumVisualDelay = 0.32
            case .master: minimumVisualDelay = 0.35
            }
            let rawElapsed = CFAbsoluteTimeGetCurrent() - startClock
            if rawElapsed < minimumVisualDelay {
                let waitNanos = UInt64((minimumVisualDelay - rawElapsed) * 1_000_000_000)
                try? await Task.sleep(nanoseconds: waitNanos)
            }

            guard !Task.isCancelled else { return }
            self.isAIThinking = false

            guard let result else {
                self.status = XiangqiRules.evaluateStatus(for: self.board)
                if case .finished(let winner, let reason) = self.status {
                    self.finishGame(winner: winner, reason: reason)
                }
                return
            }

            let shownTime = max(0.1, CFAbsoluteTimeGetCurrent() - startClock)
            if result.usedOpeningBook {
                self.aiStatusLine = String(format: "开局库 · %.1fs", shownTime)
            } else {
                self.aiStatusLine = String(format: "深度 %d 层 · %.1fs", result.depth, shownTime)
            }

            self.commitMove(result.move, byPlayer: false)
        }
    }

    private func finishGame(winner: PieceColor?, reason: GameEndReason) {
        timerTask?.cancel()
        checkBannerTask?.cancel()
        showCheckBanner = false
        guard !hasRecordedCurrentMatch else { return }
        hasRecordedCurrentMatch = true

        let playerResult: PlayerMatchResult
        if let winner {
            playerResult = (winner == playerSide) ? .win : .loss
        } else {
            playerResult = .draw
        }

        let rounds = max(1, (board.plyCount + 1) / 2)
        let record = ratingStore.recordMatch(
            difficulty: difficulty,
            playerSide: playerSide,
            result: playerResult,
            endReason: reason,
            totalRounds: rounds,
            durationSeconds: totalElapsedSeconds
        )
        latestMatchRecord = record

        let soundEffect: SoundHapticManager.Effect = (playerResult == .win) ? .victory : .defeat

        // 绝杀 / 困毙：先展示 3 秒居中「绝杀」印章动效，再自动弹出结算浮层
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
                withAnimation(.spring(response: 0.35, dampingFraction: 0.85)) {
                    self.showSettlementOverlay = true
                }
            }
        } else {
            SoundHapticManager.shared.play(
                soundEffect,
                soundEnabled: ratingStore.soundEnabled,
                hapticsEnabled: ratingStore.hapticsEnabled
            )
            withAnimation(.spring(response: 0.35, dampingFraction: 0.85)) {
                showSettlementOverlay = true
            }
        }
    }

    public func dismissSettlementOverlay() {
        withAnimation(.easeOut(duration: 0.2)) {
            showSettlementOverlay = false
        }
    }

    private func triggerCheckBanner(text: String) {
        checkBannerTask?.cancel()
        checkBannerText = text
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

    private func startClock() {
        timerTask?.cancel()
        timerTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 1_000_000_000)
                guard let self, !Task.isCancelled, !self.status.isFinished else { break }
                self.totalElapsedSeconds += 1
                if self.board.sideToMove == self.playerSide {
                    self.playerElapsedSeconds += 1
                } else {
                    self.aiElapsedSeconds += 1
                }
            }
        }
    }

    private func cancelPendingTasks() {
        aiTask?.cancel()
        hintTask?.cancel()
        timerTask?.cancel()
        checkBannerTask?.cancel()
        checkmateRevealTask?.cancel()
        captureEffectTask?.cancel()
        toastTask?.cancel()
    }

    public static func formatClock(_ seconds: Int) -> String {
        let mins = seconds / 60
        let secs = seconds % 60
        return String(format: "%02d:%02d", mins, secs)
    }
}
