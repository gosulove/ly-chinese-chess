import SwiftUI

/// 核心页面 2：人机对局页
public struct GameView: View {
    @StateObject private var viewModel: GameViewModel
    @ObservedObject private var ratingStore: RatingStore

    let onOpenStats: () -> Void
    let onDismissToHome: () -> Void

    @State private var showNewGameConfirm = false
    @State private var showResignConfirm = false
    @State private var pendingDifficultySwitch: AIDifficulty?

    public init(
        difficulty: AIDifficulty,
        playerSide: PieceColor,
        ratingStore: RatingStore,
        onOpenStats: @escaping () -> Void,
        onDismissToHome: @escaping () -> Void
    ) {
        self._ratingStore = ObservedObject(wrappedValue: ratingStore)
        self._viewModel = StateObject(
            wrappedValue: GameViewModel(
                difficulty: difficulty,
                playerSide: playerSide,
                ratingStore: ratingStore
            )
        )
        self.onOpenStats = onOpenStats
        self.onDismissToHome = onDismissToHome
    }

    public var body: some View {
        ZStack {
            RicePaperBackground(showBambooAccents: true)

            VStack(spacing: 8) {
                topNavigationBar

                // 上方：AI 对手信息卡片
                aiTopCard
                    .padding(.horizontal, 14)

                // 居中的标准 9×10 中国象棋竹木棋盘（极窄边距以最大化横向占比）
                ZStack {
                    XiangqiBoardView(viewModel: viewModel)
                        .padding(.horizontal, 2)

                    // 轻量「将军！」文字浮层提示
                    if viewModel.showCheckBanner {
                        Text(viewModel.checkBannerText)
                            .font(XiangqiTheme.displayTitleFont(size: 28))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 28)
                            .padding(.vertical, 10)
                            .background(
                                Capsule()
                                    .fill(
                                        LinearGradient(
                                            colors: [XiangqiTheme.vermilion, XiangqiTheme.vermilionDark],
                                            startPoint: .top,
                                            endPoint: .bottom
                                        )
                                    )
                                    .shadow(color: XiangqiTheme.vermilion.opacity(0.4), radius: 10, x: 0, y: 4)
                            )
                            .transition(.scale.combined(with: .opacity))
                            .allowsHitTesting(false)
                    }
                }
                .frame(maxHeight: .infinity)

                // 下方：玩家昵称卡片 + 轮次/僵持轻提示 + 轻量局面评估条 + 工具栏
                VStack(spacing: 6) {
                    playerBottomCard
                    turnIndicatorRow
                    if viewModel.showStalemateDrawHint {
                        stalemateHintPill
                    }
                    evaluationBarRow
                    bottomToolbar
                }
                .padding(.horizontal, 12)
                .padding(.bottom, 8)
            }
            .frame(maxWidth: 620)
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            // 轻量顶部状态 Toast（如「AI 拒绝求和」）
            if let toast = viewModel.toastMessage {
                VStack {
                    Text(toast)
                        .font(.system(size: 13.5, weight: .medium))
                        .foregroundStyle(XiangqiTheme.inkPrimary)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 9)
                        .background(
                            Capsule()
                                .fill(XiangqiTheme.cardBackground)
                                .overlay(Capsule().stroke(XiangqiTheme.cardSelectedBorder, lineWidth: 1.2))
                                .shadow(color: Color.black.opacity(0.12), radius: 8, x: 0, y: 4)
                        )
                        .padding(.top, 56)
                    Spacer()
                }
                .transition(.move(edge: .top).combined(with: .opacity))
                .allowsHitTesting(false)
            }

            // 屏幕正中央醒目「绝杀」印章动效（停留 3 秒后弹出结算浮层）
            if viewModel.showCheckmateBanner {
                CheckmateSealBanner(subtitle: viewModel.checkmateSubtitle)
                    .transition(.scale(scale: 0.72).combined(with: .opacity))
            }

            // 终局胜负结算浮层（右上角 × 关闭后可留盘复盘）
            if viewModel.showSettlementOverlay, let record = viewModel.latestMatchRecord {
                GameOverOverlay(
                    record: record,
                    onPlayAgain: {
                        viewModel.startNewGame()
                    },
                    onOpenStats: {
                        viewModel.showSettlementOverlay = false
                        onOpenStats()
                    },
                    onBackHome: {
                        onDismissToHome()
                    },
                    onClose: {
                        viewModel.dismissSettlementOverlay()
                    }
                )
                .transition(.opacity)
            }
        }
        .navigationBarBackButtonHidden(true)
        .toolbar(.hidden, for: .navigationBar)
        .alert("重新开始对局？", isPresented: $showNewGameConfirm) {
            Button("重新开局", role: .destructive) {
                viewModel.startNewGame()
            }
            Button("继续当前对局", role: .cancel) {}
        } message: {
            Text("当前尚未分出胜负，重新开局不会扣除 Elo 积分。")
        }
        .alert("确认认输？", isPresented: $showResignConfirm) {
            Button("确认认输", role: .destructive) {
                viewModel.resign()
            }
            Button("再想想", role: .cancel) {}
        } message: {
            Text("认输将按本局难度（\(viewModel.difficulty.title)）结算 Elo 积分（\(viewModel.difficulty.lossEloDelta)）。")
        }
        .alert(
            "切换至\(pendingDifficultySwitch?.title ?? "")难度？",
            isPresented: Binding(
                get: { pendingDifficultySwitch != nil },
                set: { if !$0 { pendingDifficultySwitch = nil } }
            )
        ) {
            Button("切换并开始新局", role: .destructive) {
                if let next = pendingDifficultySwitch {
                    viewModel.startNewGame(difficulty: next)
                }
                pendingDifficultySwitch = nil
            }
            Button("取消", role: .cancel) {
                pendingDifficultySwitch = nil
            }
        } message: {
            Text("切换难度将重新开局，当前棋局进度不会保留。")
        }
    }

    // MARK: - 顶部导航栏（返回 + 人机对战·难度 + 局面评估胶囊与音效）

    private var topNavigationBar: some View {
        HStack(spacing: 8) {
            CircleBackButton(action: onDismissToHome)

            Spacer()

            Menu {
                ForEach(AIDifficulty.allCases) { diff in
                    Button {
                        guard diff != viewModel.difficulty else { return }
                        if viewModel.hasPlayerMadeMove && !viewModel.status.isFinished {
                            pendingDifficultySwitch = diff
                        } else {
                            viewModel.startNewGame(difficulty: diff)
                        }
                    } label: {
                        if diff == viewModel.difficulty {
                            Label("\(diff.title)（当前）", systemImage: "checkmark")
                        } else {
                            Text("\(diff.title) · \(diff.subtitle)")
                        }
                    }
                }
            } label: {
                HStack(spacing: 4) {
                    Text("人机对战 · \(viewModel.difficulty.title)")
                        .font(XiangqiTheme.displayTitleFont(size: 18))
                        .foregroundStyle(XiangqiTheme.inkPrimary)
                    Image(systemName: "chevron.down")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(XiangqiTheme.inkSecondary)
                }
            }

            Spacer()

            HStack(spacing: 6) {
                Text("局面 \(viewModel.formattedEvaluationText)")
                    .font(.system(size: 12, weight: .semibold, design: .monospaced))
                    .foregroundStyle(XiangqiTheme.boardLineColor)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 5)
                    .background(
                        Capsule()
                            .fill(XiangqiTheme.parchmentTint)
                            .overlay(Capsule().stroke(XiangqiTheme.cardSelectedBorder.opacity(0.6), lineWidth: 1))
                    )

                Button(action: { viewModel.toggleSound() }) {
                    Image(systemName: ratingStore.soundEnabled ? "speaker.wave.2.fill" : "speaker.slash.fill")
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(ratingStore.soundEnabled ? XiangqiTheme.goldAccent : XiangqiTheme.inkTertiary)
                        .frame(width: 28, height: 28)
                }
                .accessibilityLabel(ratingStore.soundEnabled ? "关闭音效" : "开启音效")
            }
        }
        .padding(.horizontal, 14)
        .padding(.top, 4)
    }

    // MARK: - 上方 AI 对手信息卡片

    private var aiTopCard: some View {
        let isAITurn = !viewModel.status.isFinished && viewModel.board.sideToMove == viewModel.aiSide
        return HStack(spacing: 10) {
            ZStack {
                Circle()
                    .fill(XiangqiTheme.parchmentTint)
                    .overlay(Circle().stroke(isAITurn ? XiangqiTheme.cardSelectedBorder : XiangqiTheme.cardBorder, lineWidth: isAITurn ? 1.5 : 1))
                    .frame(width: 38, height: 38)
                if viewModel.isAIThinking {
                    ProgressView()
                        .scaleEffect(0.76)
                        .tint(XiangqiTheme.vermilion)
                } else {
                    Image(systemName: "cpu")
                        .font(.system(size: 16, weight: .medium))
                        .foregroundStyle(XiangqiTheme.boardLineColor)
                }
            }

            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 4) {
                    Text("AI ·")
                        .foregroundStyle(XiangqiTheme.inkPrimary)
                    Text(viewModel.aiSide.displayName)
                        .foregroundStyle(viewModel.aiSide == .red ? XiangqiTheme.vermilion : XiangqiTheme.blackPieceText)
                }
                .font(.system(size: 15, weight: .bold))

                Text("\(viewModel.difficulty.title) AI · \(viewModel.aiStatusLine)")
                    .font(.system(size: 11.5))
                    .foregroundStyle(viewModel.isAIThinking ? XiangqiTheme.vermilion : XiangqiTheme.inkSecondary)
                    .lineLimit(1)
            }

            Spacer()

            Text(GameViewModel.formatClock(viewModel.aiElapsedSeconds))
                .font(.system(size: 16, weight: .bold, design: .monospaced))
                .foregroundStyle(XiangqiTheme.inkPrimary)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 9)
        .background(
            RoundedRectangle(cornerRadius: 13, style: .continuous)
                .fill(XiangqiTheme.cardBackground)
                .overlay(
                    RoundedRectangle(cornerRadius: 13, style: .continuous)
                        .stroke(isAITurn ? XiangqiTheme.cardSelectedBorder : XiangqiTheme.cardBorder, lineWidth: isAITurn ? 1.5 : 1)
                )
        )
    }

    // MARK: - 下方玩家信息卡片（展示永久昵称、执子与 Elo）

    private var playerBottomCard: some View {
        let isPlayerTurn = !viewModel.status.isFinished && viewModel.board.sideToMove == viewModel.playerSide
        return HStack(spacing: 10) {
            ZStack {
                Circle()
                    .fill(XiangqiTheme.parchmentTint)
                    .overlay(Circle().stroke(isPlayerTurn ? XiangqiTheme.cardSelectedBorder : XiangqiTheme.cardBorder, lineWidth: isPlayerTurn ? 1.5 : 1))
                    .frame(width: 38, height: 38)
                Image(systemName: "person.crop.circle.fill")
                    .font(.system(size: 17))
                    .foregroundStyle(viewModel.playerSide == .red ? XiangqiTheme.vermilion : XiangqiTheme.boardLineColor)
            }

            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 4) {
                    Text(ratingStore.displayNickname)
                        .foregroundStyle(XiangqiTheme.inkPrimary)
                        .lineLimit(1)
                    Text("· \(viewModel.playerSide.displayName)")
                        .foregroundStyle(viewModel.playerSide == .red ? XiangqiTheme.vermilion : XiangqiTheme.blackPieceText)
                }
                .font(.system(size: 15, weight: .bold))

                Text("我方执\(viewModel.playerSide.shortName) · Elo \(ratingStore.currentElo)")
                    .font(.system(size: 11.5))
                    .foregroundStyle(XiangqiTheme.inkSecondary)
            }

            Spacer()

            Text(viewModel.formattedPlayerTime)
                .font(.system(size: 16, weight: .bold, design: .monospaced))
                .foregroundStyle(XiangqiTheme.inkPrimary)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 9)
        .background(
            RoundedRectangle(cornerRadius: 13, style: .continuous)
                .fill(XiangqiTheme.cardBackground)
                .overlay(
                    RoundedRectangle(cornerRadius: 13, style: .continuous)
                        .stroke(isPlayerTurn ? XiangqiTheme.cardSelectedBorder : XiangqiTheme.cardBorder, lineWidth: isPlayerTurn ? 1.5 : 1)
                )
        )
    }

    // MARK: - 轮次与局面评估条

    private var turnIndicatorRow: some View {
        HStack(spacing: 6) {
            Circle()
                .fill(viewModel.board.sideToMove == .red ? XiangqiTheme.vermilion : XiangqiTheme.blackPieceText)
                .frame(width: 9, height: 9)
                .overlay(
                    Circle().stroke(XiangqiTheme.cardBorder, lineWidth: 1)
                )
            Text(viewModel.turnStatusText)
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(
                    {
                        if case .check = viewModel.status {
                            return XiangqiTheme.vermilion
                        }
                        return XiangqiTheme.inkSecondary
                    }()
                )
        }
    }

    private var stalemateHintPill: some View {
        Button {
            viewModel.offerDraw()
        } label: {
            Text("已连续多步无吃子，点击可求和或继续对弈")
                .font(.system(size: 11.5, weight: .medium))
                .foregroundStyle(XiangqiTheme.boardLineColor)
                .padding(.horizontal, 12)
                .padding(.vertical, 5)
                .frame(maxWidth: .infinity)
                .background(
                    Capsule()
                        .fill(XiangqiTheme.cardSelectedFill)
                        .overlay(Capsule().stroke(XiangqiTheme.cardSelectedBorder.opacity(0.7), lineWidth: 1))
                )
        }
        .buttonStyle(.plain)
        .disabled(!viewModel.canOfferDraw)
    }

    private var evaluationBarRow: some View {
        HStack(spacing: 10) {
            GeometryReader { geo in
                let clamped = min(max(viewModel.evaluationScore, -10.0), 10.0)
                let redFraction = 0.5 + (clamped / 20.0)
                let markerX = geo.size.width * redFraction

                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(XiangqiTheme.parchmentTint)
                        .overlay(Capsule().stroke(XiangqiTheme.cardBorder, lineWidth: 0.8))

                    // 红方优势暖金/朱红填充
                    Capsule()
                        .fill(
                            LinearGradient(
                                colors: [XiangqiTheme.goldAccent.opacity(0.62), XiangqiTheme.vermilion.opacity(0.68)],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                        .frame(width: max(6, markerX))

                    // 中心均势刻度
                    Rectangle()
                        .fill(XiangqiTheme.boardLineColor.opacity(0.45))
                        .frame(width: 1.5, height: 12)
                        .position(x: geo.size.width * 0.5, y: 5)
                }
            }
            .frame(height: 10)

            Text(viewModel.formattedEvaluationText)
                .font(.system(size: 13, weight: .semibold, design: .monospaced))
                .foregroundStyle(viewModel.evaluationScore >= 0 ? XiangqiTheme.vermilion : XiangqiTheme.inkPrimary)
                .frame(width: 44, alignment: .trailing)
        }
    }

    // MARK: - 底部工具栏（悔棋 / 提示 / 求和 / 新局 / 认输）

    private var bottomToolbar: some View {
        HStack(spacing: 6) {
            GameToolbarButton(
                title: "悔棋",
                systemImage: "arrow.uturn.backward",
                isEnabled: viewModel.canUndo
            ) {
                viewModel.undoMove()
            }

            GameToolbarButton(
                title: viewModel.isHintComputing ? "计算" : "提示",
                systemImage: "lightbulb",
                isEnabled: viewModel.canRequestHint
            ) {
                viewModel.requestHint()
            }

            GameToolbarButton(
                title: "求和",
                systemImage: "hands.clap",
                isEnabled: viewModel.canOfferDraw
            ) {
                viewModel.offerDraw()
            }

            GameToolbarButton(
                title: "新局",
                systemImage: "arrow.clockwise",
                isEnabled: true
            ) {
                if viewModel.hasPlayerMadeMove && !viewModel.status.isFinished {
                    showNewGameConfirm = true
                } else {
                    viewModel.startNewGame()
                }
            }

            GameToolbarButton(
                title: "认输",
                systemImage: "flag",
                isEnabled: !viewModel.status.isFinished
            ) {
                showResignConfirm = true
            }
        }
        .padding(.top, 2)
    }
}

private struct GameToolbarButton: View {
    let title: String
    let systemImage: String
    let isEnabled: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 3.5) {
                Image(systemName: systemImage)
                    .font(.system(size: 12.5, weight: .medium))
                Text(title)
                    .font(.system(size: 12.5, weight: .medium))
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .foregroundStyle(isEnabled ? XiangqiTheme.inkPrimary : XiangqiTheme.inkTertiary.opacity(0.65))
            .frame(maxWidth: .infinity)
            .padding(.vertical, 10)
            .background(
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .fill(XiangqiTheme.cardBackground)
                    .overlay(
                        RoundedRectangle(cornerRadius: 11, style: .continuous)
                            .stroke(XiangqiTheme.cardBorder, lineWidth: 1)
                    )
            )
            .opacity(isEnabled ? 1.0 : 0.65)
        }
        .disabled(!isEnabled)
        .buttonStyle(.plain)
    }
}
