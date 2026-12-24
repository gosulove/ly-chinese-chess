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
            RicePaperBackground(showBambooAccents: false)

            VStack(spacing: 8) {
                topNavigationBar

                VStack(spacing: 8) {
                    difficultyPillBar
                    compactRatingBanner
                    playersInfoRow
                }
                .padding(.horizontal, 14)

                // 居中的标准 9×10 中国象棋竹木棋盘
                ZStack {
                    XiangqiBoardView(viewModel: viewModel)
                        .padding(.horizontal, 10)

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

                // 轮次提示与轻量局面评估条
                VStack(spacing: 6) {
                    turnIndicatorRow
                    evaluationBarRow
                    bottomToolbar
                }
                .padding(.horizontal, 14)

                SignatureFooterView()
            }
            .frame(maxWidth: 620)
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            // 终局胜负结算浮层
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

    // MARK: - 顶部导航栏

    private var topNavigationBar: some View {
        HStack {
            Button(action: onDismissToHome) {
                HStack(spacing: 4) {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 16, weight: .semibold))
                    Text("首页")
                        .font(.system(size: 15, weight: .medium))
                }
                .foregroundStyle(XiangqiTheme.inkSecondary)
                .padding(.vertical, 6)
                .padding(.trailing, 8)
            }

            Spacer()

            Text("中国象棋 · 人机对战")
                .font(XiangqiTheme.displayTitleFont(size: 18))
                .foregroundStyle(XiangqiTheme.inkPrimary)

            Spacer()

            Button(action: { viewModel.toggleSound() }) {
                Image(systemName: ratingStore.soundEnabled ? "speaker.wave.2.fill" : "speaker.slash.fill")
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(ratingStore.soundEnabled ? XiangqiTheme.goldAccent : XiangqiTheme.inkTertiary)
                    .frame(width: 48, alignment: .trailing)
                    .padding(.vertical, 6)
            }
            .accessibilityLabel(ratingStore.soundEnabled ? "关闭音效" : "开启音效")
        }
        .padding(.horizontal, 14)
        .padding(.top, 4)
    }

    // MARK: - 顶部难度分段标签

    private var difficultyPillBar: some View {
        HStack(spacing: 4) {
            ForEach(AIDifficulty.allCases) { diff in
                let isSelected = (viewModel.difficulty == diff)
                Button {
                    guard diff != viewModel.difficulty else { return }
                    if viewModel.hasPlayerMadeMove && !viewModel.status.isFinished {
                        pendingDifficultySwitch = diff
                    } else {
                        viewModel.startNewGame(difficulty: diff)
                    }
                } label: {
                    Text(isSelected ? "\(diff.title) (当前)" : diff.title)
                        .font(.system(size: 13, weight: isSelected ? .semibold : .medium))
                        .foregroundStyle(isSelected ? XiangqiTheme.inkPrimary : XiangqiTheme.inkSecondary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 7)
                        .background(
                            Capsule()
                                .fill(isSelected ? XiangqiTheme.cardSelectedBorder.opacity(0.32) : Color.clear)
                        )
                }
                .buttonStyle(.plain)
            }
        }
        .padding(3)
        .background(
            Capsule()
                .fill(XiangqiTheme.parchmentTint)
                .overlay(
                    Capsule().stroke(XiangqiTheme.cardBorder, lineWidth: 0.8)
                )
        )
    }

    // MARK: - 精简水平评估条

    private var compactRatingBanner: some View {
        Button(action: onOpenStats) {
            HStack(spacing: 8) {
                VStack(spacing: 2) {
                    Text("水平评估：\(ratingStore.rankTier.title) (Elo \(ratingStore.currentElo))")
                        .font(.system(size: 13.5, weight: .semibold))
                        .foregroundStyle(XiangqiTheme.inkPrimary)
                    Text("胜率 \(ratingStore.overallWinRateText) · 对局 \(ratingStore.totalGames)场")
                        .font(.system(size: 11.5))
                        .foregroundStyle(XiangqiTheme.inkSecondary)
                }
                .frame(maxWidth: .infinity)
            }
            .padding(.vertical, 7)
            .padding(.horizontal, 12)
            .background(
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .fill(XiangqiTheme.cardBackground)
                    .overlay(
                        RoundedRectangle(cornerRadius: 11, style: .continuous)
                            .stroke(XiangqiTheme.cardBorder, lineWidth: 1)
                    )
            )
        }
        .buttonStyle(.plain)
    }

    // MARK: - AI 与玩家精简对局信息栏

    private var playersInfoRow: some View {
        HStack(spacing: 8) {
            // 左侧：AI 信息与搜索状态
            HStack(spacing: 8) {
                ZStack {
                    Circle()
                        .fill(XiangqiTheme.parchmentTint)
                        .overlay(Circle().stroke(XiangqiTheme.cardBorder, lineWidth: 1))
                        .frame(width: 34, height: 34)
                    if viewModel.isAIThinking {
                        ProgressView()
                            .scaleEffect(0.72)
                            .tint(XiangqiTheme.vermilion)
                    } else {
                        Image(systemName: "cpu")
                            .font(.system(size: 15, weight: .medium))
                            .foregroundStyle(XiangqiTheme.boardLineColor)
                    }
                }

                VStack(alignment: .leading, spacing: 2) {
                    Text(viewModel.difficulty.aiDisplayName)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(XiangqiTheme.inkPrimary)
                        .lineLimit(1)
                    Text(viewModel.aiStatusLine)
                        .font(.system(size: 11))
                        .foregroundStyle(viewModel.isAIThinking ? XiangqiTheme.vermilion : XiangqiTheme.inkSecondary)
                        .lineLimit(1)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            // 中间：总计时胶囊
            Text(viewModel.formattedTotalTime)
                .font(.system(size: 13, weight: .semibold, design: .monospaced))
                .foregroundStyle(XiangqiTheme.inkPrimary)
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(XiangqiTheme.parchmentTint)
                        .overlay(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .stroke(XiangqiTheme.cardBorder, lineWidth: 0.9)
                        )
                )

            // 右侧：玩家执子与 Elo
            VStack(alignment: .trailing, spacing: 2) {
                HStack(spacing: 4) {
                    Text("我方 ·")
                        .foregroundStyle(XiangqiTheme.inkPrimary)
                    Text(viewModel.playerSide.displayName)
                        .foregroundStyle(viewModel.playerSide == .red ? XiangqiTheme.vermilion : XiangqiTheme.blackPieceText)
                }
                .font(.system(size: 13, weight: .semibold))
                .lineLimit(1)

                Text("用时 \(viewModel.formattedPlayerTime) · Elo \(ratingStore.currentElo)")
                    .font(.system(size: 11))
                    .foregroundStyle(XiangqiTheme.inkSecondary)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .trailing)
        }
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

    // MARK: - 底部极简工具栏（悔棋 / 提示 / 新局 / 认输）

    private var bottomToolbar: some View {
        HStack(spacing: 10) {
            GameToolbarButton(
                title: "悔棋",
                systemImage: "arrow.uturn.backward",
                isEnabled: viewModel.canUndo
            ) {
                viewModel.undoMove()
            }

            GameToolbarButton(
                title: viewModel.isHintComputing ? "计算中" : "提示",
                systemImage: "lightbulb",
                isEnabled: viewModel.canRequestHint
            ) {
                viewModel.requestHint()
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
            HStack(spacing: 5) {
                Image(systemName: systemImage)
                    .font(.system(size: 13.5, weight: .medium))
                Text(title)
                    .font(.system(size: 13.5, weight: .medium))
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
