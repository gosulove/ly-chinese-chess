import SwiftUI

/// 页面 8 & 9：好友切磋对局页 + 悔棋/求和/重开交互弹窗 + 结算浮层（不计入 Elo）
public struct OnlineGameView: View {
    @ObservedObject var onlineVM: OnlineGameViewModel
    let onReturnToLobby: () -> Void

    @State private var showExitConfirm = false
    @State private var showResignConfirm = false

    public init(onlineVM: OnlineGameViewModel, onReturnToLobby: @escaping () -> Void) {
        self.onlineVM = onlineVM
        self.onReturnToLobby = onReturnToLobby
    }

    public var body: some View {
        ZStack {
            RicePaperBackground(showBambooAccents: true)

            VStack(spacing: 8) {
                topBar

                // 上方：对手信息栏
                playerBannerCard(
                    name: onlineVM.opponentDisplayName,
                    side: onlineVM.opponentSide,
                    subtitle: onlineVM.opponentOnline
                        ? (onlineVM.activeTimeControl.hasTimeLimit ? onlineVM.activeTimeControl.summaryText : "连线正常")
                        : "对方已离线",
                    timerText: onlineVM.formattedOpponentTime,
                    stepTimerText: onlineVM.opponentStepTimeBadge,
                    timerUrgent: onlineVM.isOpponentTotalTimeUrgent,
                    stepTimerUrgent: onlineVM.isStepTimeUrgent,
                    isActiveTurn: !onlineVM.status.isFinished && onlineVM.board.sideToMove == onlineVM.opponentSide,
                    isSelf: false
                )
                .padding(.horizontal, 14)

                // 居中 9×10 标准竹木棋盘（最小边距以最大化横向占比）
                ZStack {
                    XiangqiInteractiveBoard(
                        board: onlineVM.board,
                        playerSide: onlineVM.mySide,
                        selectedPosition: onlineVM.selectedPosition,
                        legalTargets: onlineVM.legalTargets,
                        lastMove: onlineVM.lastMove,
                        hintMove: nil,
                        captureEffect: onlineVM.activeCaptureEffect,
                        isInteractive: onlineVM.isMyTurn,
                        onTap: { onlineVM.handleTap(at: $0) },
                        onSelect: { onlineVM.selectPiece(at: $0) },
                        onDragMove: { from, to in _ = onlineVM.attemptDragMove(from: from, to: to) }
                    )
                    .padding(.horizontal, 2)

                    if onlineVM.showCheckBanner {
                        Text("将军！")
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

                // 下方：我方信息栏 + 僵持提示/轮次胶囊 + 三键工具栏（无局势评估条与提示）
                VStack(spacing: 8) {
                    playerBannerCard(
                        name: onlineVM.myDisplayName,
                        side: onlineVM.mySide,
                        subtitle: onlineVM.activeTimeControl.totalTimeSeconds > 0
                            ? "我方执\(onlineVM.mySide.shortName) · 局时倒计时"
                            : "我方执\(onlineVM.mySide.shortName) · 累计用时",
                        timerText: onlineVM.formattedMyTime,
                        stepTimerText: onlineVM.myStepTimeBadge,
                        timerUrgent: onlineVM.isMyTotalTimeUrgent,
                        stepTimerUrgent: onlineVM.isStepTimeUrgent,
                        isActiveTurn: !onlineVM.status.isFinished && onlineVM.board.sideToMove == onlineVM.mySide,
                        isSelf: true
                    )

                    if onlineVM.showStalemateDrawHint {
                        Button {
                            onlineVM.requestDraw()
                        } label: {
                            HStack(spacing: 6) {
                                Image(systemName: "hands.clap")
                                    .font(.system(size: 12, weight: .semibold))
                                    .foregroundStyle(XiangqiTheme.vermilion)
                                Text("已连续多步无吃子，点击可求和或继续对弈")
                                    .font(.system(size: 12, weight: .medium))
                                    .foregroundStyle(XiangqiTheme.inkPrimary)
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.85)
                            }
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .frame(maxWidth: .infinity)
                            .background(
                                Capsule()
                                    .fill(XiangqiTheme.parchmentTint)
                                    .overlay(Capsule().stroke(XiangqiTheme.cardSelectedBorder.opacity(0.8), lineWidth: 1))
                            )
                        }
                        .buttonStyle(.plain)
                        .disabled(!onlineVM.canRequestDraw)
                    }

                    turnPill
                    bottomThreeButtonBar
                }
                .padding(.horizontal, 14)
                .padding(.bottom, 8)
            }
            .frame(maxWidth: 620)
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            // 轻量顶部状态 Toast
            if let toast = onlineVM.toastMessage {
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
                        .padding(.top, 58)
                    Spacer()
                }
                .transition(.move(edge: .top).combined(with: .opacity))
                .allowsHitTesting(false)
            }

            // 收到对方悔棋 / 求和 / 再来一局请求确认弹窗
            if let request = onlineVM.incomingRequest {
                OnlineRequestModal(
                    request: request,
                    onReject: {
                        switch request {
                        case .undo:    onlineVM.respondToUndo(accepted: false)
                        case .draw:    onlineVM.respondToDraw(accepted: false)
                        case .rematch: onlineVM.respondToRematch(accepted: false)
                        }
                    },
                    onAccept: {
                        switch request {
                        case .undo:    onlineVM.respondToUndo(accepted: true)
                        case .draw:    onlineVM.respondToDraw(accepted: true)
                        case .rematch: onlineVM.respondToRematch(accepted: true)
                        }
                    }
                )
                .transition(.opacity)
            }

            // 屏幕正中央醒目「绝杀」印章动效（停留 3 秒后弹出结算浮层）
            if onlineVM.showCheckmateBanner {
                CheckmateSealBanner(subtitle: onlineVM.checkmateSubtitle)
                    .transition(.scale(scale: 0.72).combined(with: .opacity))
            }

            // 好友切磋结算弹窗（标注不计入 Elo，右上角 × 关闭后可留盘复盘）
            if onlineVM.showSettlementOverlay, let summary = onlineVM.settlement, onlineVM.incomingRequest == nil {
                OnlineGameOverModal(
                    summary: summary,
                    waitingForRematch: onlineVM.waitingForRematchReply,
                    opponentOnline: onlineVM.opponentOnline,
                    onRematch: {
                        onlineVM.requestRematch()
                    },
                    onReturnLobby: {
                        onlineVM.leaveMatchToLobby()
                        onReturnToLobby()
                    },
                    onClose: {
                        onlineVM.dismissSettlementOverlay()
                    }
                )
                .transition(.opacity)
            }
        }
        .navigationBarBackButtonHidden(true)
        .toolbar(.hidden, for: .navigationBar)
        .alert("退出当前联机对局？", isPresented: $showExitConfirm) {
            Button("确认退出", role: .destructive) {
                onlineVM.leaveMatchToLobby()
                onReturnToLobby()
            }
            Button("继续对局", role: .cancel) {}
        } message: {
            Text("离开房间将中断当前好友切磋对局。")
        }
        .alert("确认认输？", isPresented: $showResignConfirm) {
            Button("确认认输", role: .destructive) {
                onlineVM.resign()
            }
            Button("再想想", role: .cancel) {}
        } message: {
            Text("认输将直接结束本局，好友切磋不计入 Elo 评分。")
        }
    }

    private var topBar: some View {
        HStack {
            CircleBackButton {
                if onlineVM.status.isFinished {
                    onlineVM.leaveMatchToLobby()
                    onReturnToLobby()
                } else {
                    showExitConfirm = true
                }
            }

            Spacer()

            Text("房间 \(onlineVM.roomCode) · 好友切磋")
                .font(XiangqiTheme.displayTitleFont(size: 17.5))
                .foregroundStyle(XiangqiTheme.inkPrimary)
                .lineLimit(1)

            Spacer()

            ConnectionStatusBadge(
                state: (onlineVM.connectionState == .connected && onlineVM.opponentOnline) ? .connected : onlineVM.connectionState,
                connectedLabel: "在线"
            )
        }
        .padding(.horizontal, 14)
        .padding(.top, 4)
    }

    private func playerBannerCard(
        name: String,
        side: PieceColor,
        subtitle: String,
        timerText: String,
        stepTimerText: String?,
        timerUrgent: Bool,
        stepTimerUrgent: Bool,
        isActiveTurn: Bool,
        isSelf: Bool
    ) -> some View {
        HStack(spacing: 10) {
            ZStack {
                Circle()
                    .fill(XiangqiTheme.parchmentTint)
                    .overlay(Circle().stroke(isActiveTurn ? XiangqiTheme.cardSelectedBorder : XiangqiTheme.cardBorder, lineWidth: isActiveTurn ? 1.5 : 1))
                    .frame(width: 38, height: 38)
                Image(systemName: isSelf ? "person.crop.circle.fill" : "person.fill")
                    .font(.system(size: 17))
                    .foregroundStyle(side == .red ? XiangqiTheme.vermilion : XiangqiTheme.boardLineColor)
            }

            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 5) {
                    Text(name)
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(XiangqiTheme.inkPrimary)
                        .lineLimit(1)
                    Text("· \(side.displayName)")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(side == .red ? XiangqiTheme.vermilion : XiangqiTheme.blackPieceText)
                }

                Text(subtitle)
                    .font(.system(size: 11.5))
                    .foregroundStyle(XiangqiTheme.inkSecondary)
                    .lineLimit(1)
            }

            Spacer()

            VStack(alignment: .trailing, spacing: 3) {
                Text(timerText)
                    .font(.system(size: 16, weight: .bold, design: .monospaced))
                    .foregroundStyle(timerUrgent ? XiangqiTheme.vermilion : XiangqiTheme.inkPrimary)

                if let stepTimerText {
                    Text(stepTimerText)
                        .font(.system(size: 11, weight: .bold, design: .monospaced))
                        .foregroundStyle(stepTimerUrgent ? .white : XiangqiTheme.vermilion)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2)
                        .background(
                            Capsule()
                                .fill(stepTimerUrgent ? XiangqiTheme.vermilion : XiangqiTheme.lossBadgeFill)
                        )
                }
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 9)
        .background(
            RoundedRectangle(cornerRadius: 13, style: .continuous)
                .fill(XiangqiTheme.cardBackground)
                .overlay(
                    RoundedRectangle(cornerRadius: 13, style: .continuous)
                        .stroke(isActiveTurn ? XiangqiTheme.cardSelectedBorder : XiangqiTheme.cardBorder, lineWidth: isActiveTurn ? 1.5 : 1)
                )
        )
    }

    private var turnPill: some View {
        HStack(spacing: 6) {
            Circle()
                .fill(onlineVM.board.sideToMove == .red ? XiangqiTheme.vermilion : XiangqiTheme.blackPieceText)
                .frame(width: 8, height: 8)
            Text(onlineVM.turnStatusText)
                .font(.system(size: 12.5, weight: .semibold))
                .foregroundStyle(XiangqiTheme.inkPrimary)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 6)
        .background(
            Capsule()
                .fill(XiangqiTheme.parchmentTint)
                .overlay(Capsule().stroke(XiangqiTheme.cardBorder, lineWidth: 1))
        )
    }

    private var bottomThreeButtonBar: some View {
        HStack(spacing: 10) {
            if onlineVM.status.isFinished {
                OnlineActionButton(
                    title: onlineVM.waitingForRematchReply ? "等待确认" : "新局",
                    systemImage: "arrow.clockwise",
                    isEnabled: onlineVM.opponentOnline && !onlineVM.waitingForRematchReply
                ) {
                    onlineVM.requestRematch()
                }

                OnlineActionButton(
                    title: "结算",
                    systemImage: "trophy",
                    isEnabled: onlineVM.settlement != nil
                ) {
                    onlineVM.reopenSettlementOverlay()
                }

                OnlineActionButton(
                    title: "返回",
                    systemImage: "house",
                    isEnabled: true
                ) {
                    onlineVM.leaveMatchToLobby()
                    onReturnToLobby()
                }
            } else {
                OnlineActionButton(
                    title: onlineVM.waitingForUndoReply ? "等待回复" : "请求悔棋",
                    systemImage: "arrow.uturn.backward",
                    isEnabled: onlineVM.canRequestUndo
                ) {
                    onlineVM.requestUndo()
                }

                OnlineActionButton(
                    title: onlineVM.waitingForDrawReply ? "等待回复" : "求和",
                    systemImage: "hands.clap",
                    isEnabled: onlineVM.canRequestDraw
                ) {
                    onlineVM.requestDraw()
                }

                OnlineActionButton(
                    title: "认输",
                    systemImage: "flag",
                    isEnabled: !onlineVM.status.isFinished
                ) {
                    showResignConfirm = true
                }
            }
        }
    }
}

private struct OnlineActionButton: View {
    let title: String
    let systemImage: String
    let isEnabled: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Image(systemName: systemImage)
                    .font(.system(size: 14, weight: .medium))
                Text(title)
                    .font(.system(size: 14, weight: .medium))
            }
            .foregroundStyle(isEnabled ? XiangqiTheme.inkPrimary : XiangqiTheme.inkTertiary.opacity(0.65))
            .frame(maxWidth: .infinity)
            .padding(.vertical, 11)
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

// MARK: - 暖宣纸悔棋 / 求和 / 重开确认弹窗（参考设计稿 9）

private struct OnlineRequestModal: View {
    let request: OnlineIncomingRequest
    let onReject: () -> Void
    let onAccept: () -> Void

    private var titleText: String {
        switch request {
        case .undo:    return "好友请求悔棋"
        case .draw:    return "好友请求求和"
        case .rematch: return "好友邀请再来一局"
        }
    }

    private var messageText: String {
        switch request {
        case .undo:    return "对方希望撤回上一步棋，是否同意？"
        case .draw:    return "对方提议本局握手言和，是否同意？"
        case .rematch: return "对方希望与您再切磋一局，是否接受？"
        }
    }

    private var acceptButtonText: String {
        switch request {
        case .undo:    return "同意悔棋"
        case .draw:    return "同意求和"
        case .rematch: return "接受对局"
        }
    }

    var body: some View {
        ZStack {
            Color(red: 0.18, green: 0.14, blue: 0.09)
                .opacity(0.36)
                .ignoresSafeArea()

            VStack(spacing: 18) {
                ZStack {
                    Circle()
                        .fill(
                            RadialGradient(
                                colors: [XiangqiTheme.pieceWoodLight, XiangqiTheme.pieceWoodDark],
                                center: .init(x: 0.35, y: 0.3),
                                startRadius: 4,
                                endRadius: 36
                            )
                        )
                        .frame(width: 64, height: 64)
                        .overlay(Circle().stroke(XiangqiTheme.pieceRim, lineWidth: 1.6))
                        .overlay(Circle().inset(by: 5).stroke(XiangqiTheme.boardLineColor.opacity(0.35), lineWidth: 1))

                    Image(systemName: request == .rematch ? "arrow.triangle.2.circlepath" : "hands.clap.fill")
                        .font(.system(size: 24, weight: .semibold))
                        .foregroundStyle(XiangqiTheme.boardLineColor)
                }

                VStack(spacing: 8) {
                    Text(titleText)
                        .font(XiangqiTheme.displayTitleFont(size: 22))
                        .foregroundStyle(XiangqiTheme.inkPrimary)

                    Text(messageText)
                        .font(.system(size: 14))
                        .foregroundStyle(XiangqiTheme.inkSecondary)
                        .multilineTextAlignment(.center)
                }

                Divider()
                    .overlay(XiangqiTheme.cardBorder)

                HStack(spacing: 12) {
                    Button(action: onReject) {
                        Text("拒绝")
                            .font(.system(size: 15.5, weight: .semibold))
                            .foregroundStyle(XiangqiTheme.inkPrimary)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                            .background(
                                RoundedRectangle(cornerRadius: 11, style: .continuous)
                                    .fill(XiangqiTheme.parchmentTint)
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 11, style: .continuous)
                                            .stroke(XiangqiTheme.cardBorder, lineWidth: 1)
                                    )
                            )
                    }
                    .buttonStyle(.plain)

                    Button(action: onAccept) {
                        Text(acceptButtonText)
                            .font(.system(size: 15.5, weight: .bold))
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                            .background(
                                LinearGradient(
                                    colors: [Color(red: 0.784, green: 0.251, blue: 0.173), XiangqiTheme.vermilionDark],
                                    startPoint: .top,
                                    endPoint: .bottom
                                )
                            )
                            .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(24)
            .frame(maxWidth: 330)
            .background(
                ChineseFramedCardBackground(
                    fillColor: XiangqiTheme.cardBackground,
                    borderColor: XiangqiTheme.cardSelectedBorder,
                    cornerRadius: 20
                )
            )
            .padding(.horizontal, 24)
        }
    }
}

// MARK: - 好友切磋结算弹窗（参考设计稿 10，明确标注不计入 Elo）

private struct OnlineGameOverModal: View {
    let summary: OnlineSettlementSummary
    let waitingForRematch: Bool
    let opponentOnline: Bool
    let onRematch: () -> Void
    let onReturnLobby: () -> Void
    let onClose: () -> Void

    private var medallionChar: String {
        switch summary.playerResult {
        case .win:  return "胜"
        case .loss: return "负"
        case .draw: return "和"
        }
    }

    private var medallionColor: Color {
        switch summary.playerResult {
        case .win:  return XiangqiTheme.vermilion
        case .loss: return XiangqiTheme.boardLineColor
        case .draw: return XiangqiTheme.goldAccent
        }
    }

    private var headlineText: String {
        if let winner = summary.winner {
            return "\(winner.displayName)胜 · \(summary.reason.title)"
        }
        return "双方和棋 · \(summary.reason.title)"
    }

    private var redStatusTag: String {
        if summary.winner == .red { return "胜" }
        if summary.winner == .black { return "负" }
        return "和"
    }

    private var blackStatusTag: String {
        if summary.winner == .black { return "胜" }
        if summary.winner == .red { return "负" }
        return "和"
    }

    var body: some View {
        ZStack {
            Color(red: 0.18, green: 0.14, blue: 0.09)
                .opacity(0.36)
                .ignoresSafeArea()

            VStack(spacing: 16) {
                // 顶部朱红/金棕胜利印章
                ZStack {
                    Circle()
                        .fill(
                            RadialGradient(
                                colors: [medallionColor, medallionColor.opacity(0.82)],
                                center: .init(x: 0.35, y: 0.3),
                                startRadius: 6,
                                endRadius: 42
                            )
                        )
                        .frame(width: 78, height: 78)
                        .overlay(
                            Circle()
                                .stroke(XiangqiTheme.pieceWoodLight, lineWidth: 3)
                        )
                        .overlay(
                            Circle()
                                .inset(by: 5)
                                .stroke(XiangqiTheme.pieceWoodLight.opacity(0.75), style: StrokeStyle(lineWidth: 1.5, dash: [4, 3]))
                        )
                        .shadow(color: medallionColor.opacity(0.35), radius: 10, x: 0, y: 5)

                    Text(medallionChar)
                        .font(XiangqiTheme.pieceFont(size: 36))
                        .foregroundStyle(XiangqiTheme.pieceWoodLight)
                }

                VStack(spacing: 6) {
                    Text(headlineText)
                        .font(XiangqiTheme.displayTitleFont(size: 26))
                        .foregroundStyle(XiangqiTheme.vermilion)

                    Text("房间 \(summary.roomCode) · 共 \(summary.totalRounds) 回合 · 用时 \(GameViewModel.formatClock(summary.durationSeconds))")
                        .font(.system(size: 13))
                        .foregroundStyle(XiangqiTheme.inkSecondary)
                }

                Text("好友切磋不计入 Elo 评分")
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundStyle(XiangqiTheme.boardLineColor)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 6)
                    .background(
                        Capsule().fill(XiangqiTheme.parchmentTint)
                    )

                // 红黑双方战果名牌
                HStack(spacing: 10) {
                    sideResultChip(
                        pieceChar: "帅",
                        isRed: true,
                        label: "执红 (\(redStatusTag)) · \(summary.redName)"
                    )
                    sideResultChip(
                        pieceChar: "将",
                        isRed: false,
                        label: "执黑 (\(blackStatusTag)) · \(summary.blackName)"
                    )
                }

                VStack(spacing: 10) {
                    Button(action: onRematch) {
                        HStack(spacing: 7) {
                            if waitingForRematch {
                                ProgressView()
                                    .tint(.white)
                                    .scaleEffect(0.85)
                                Text("等待对方确认再来一局...")
                            } else {
                                Image(systemName: "arrow.clockwise")
                                Text("再来一局")
                            }
                        }
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 13)
                        .background(
                            LinearGradient(
                                colors: opponentOnline
                                    ? [Color(red: 0.784, green: 0.251, blue: 0.173), XiangqiTheme.vermilionDark]
                                    : [XiangqiTheme.inkTertiary.opacity(0.6), XiangqiTheme.inkTertiary.opacity(0.5)],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }
                    .buttonStyle(.plain)
                    .disabled(!opponentOnline || waitingForRematch)

                    Button(action: onReturnLobby) {
                        HStack(spacing: 6) {
                            Image(systemName: "house")
                            Text("返回大厅")
                        }
                        .font(.system(size: 15.5, weight: .semibold))
                        .foregroundStyle(XiangqiTheme.inkPrimary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .fill(XiangqiTheme.cardBackground)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                                        .stroke(XiangqiTheme.cardSelectedBorder.opacity(0.75), lineWidth: 1.2)
                                )
                        )
                    }
                    .buttonStyle(.plain)
                }
                .padding(.top, 4)
            }
            .padding(22)
            .frame(maxWidth: 350)
            .background(
                ChineseFramedCardBackground(
                    fillColor: XiangqiTheme.cardBackground,
                    borderColor: XiangqiTheme.cardSelectedBorder,
                    cornerRadius: 20
                )
            )
            .overlay(alignment: .topTrailing) {
                ModalCloseButton(action: onClose)
                    .padding(14)
            }
            .padding(.horizontal, 22)
        }
    }

    private func sideResultChip(pieceChar: String, isRed: Bool, label: String) -> some View {
        HStack(spacing: 6) {
            MiniPieceToken(character: pieceChar, isRed: isRed, size: 22)
            Text(label)
                .font(.system(size: 11.5, weight: .medium))
                .foregroundStyle(XiangqiTheme.inkPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 8)
        .frame(maxWidth: .infinity)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(XiangqiTheme.parchmentTint.opacity(0.65))
                .overlay(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .stroke(XiangqiTheme.cardBorder, lineWidth: 1)
                )
        )
    }
}
