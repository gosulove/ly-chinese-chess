import SwiftUI
import UIKit

/// 页面 7：等待好友加入页（大号 4 位房间号 + 复制房号 + 旋转金色光环 + 取消等待）
public struct WaitingRoomView: View {
    @ObservedObject var onlineVM: OnlineGameViewModel
    let onCancel: () -> Void

    @State private var isAnimatingRing: Bool = false
    @State private var copiedRoomCode: Bool = false

    public init(onlineVM: OnlineGameViewModel, onCancel: @escaping () -> Void) {
        self.onlineVM = onlineVM
        self.onCancel = onCancel
    }

    public var body: some View {
        VStack(spacing: 0) {
            Spacer(minLength: 12)

            waitingCard
                .padding(.horizontal, 22)
                .frame(maxWidth: 480)

            Spacer(minLength: 16)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .safeAreaInset(edge: .top, spacing: 0) {
            topBar
        }
        .background {
            RicePaperBackground(showBambooAccents: true)
        }
        .navigationBarBackButtonHidden(true)
        .toolbar(.hidden, for: .navigationBar)
        .onAppear {
            isAnimatingRing = true
        }
        .onDisappear {
            if onlineVM.isWaitingForOpponent && !onlineVM.isInActiveMatch {
                onlineVM.cancelWaitingAndLeave()
            }
        }
    }

    private var topBar: some View {
        HStack {
            CircleBackButton {
                onlineVM.cancelWaitingAndLeave()
                onCancel()
            }

            Spacer()

            Text("等待好友加入")
                .font(XiangqiTheme.displayTitleFont(size: 20))
                .foregroundStyle(XiangqiTheme.inkPrimary)

            Spacer()

            ConnectionStatusBadge(
                state: onlineVM.connectionState,
                connectedLabel: "已连接",
                onTap: {
                    if onlineVM.connectionState != .connected {
                        onlineVM.reconnect()
                    }
                }
            )
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .frame(maxWidth: 560)
        .frame(maxWidth: .infinity)
    }

    private var waitingCard: some View {
        VStack(spacing: 18) {
            // 旋转金色光环与中央「帅」木质棋子
            ZStack {
                Circle()
                    .stroke(XiangqiTheme.cardBorder.opacity(0.6), lineWidth: 1.5)
                    .frame(width: 118, height: 118)

                Circle()
                    .trim(from: 0.05, to: 0.65)
                    .stroke(
                        AngularGradient(
                            colors: [XiangqiTheme.goldAccent.opacity(0.1), XiangqiTheme.goldHighlight, XiangqiTheme.vermilion.opacity(0.7)],
                            center: .center
                        ),
                        style: StrokeStyle(lineWidth: 3.5, lineCap: .round)
                    )
                    .frame(width: 102, height: 102)
                    .rotationEffect(.degrees(isAnimatingRing ? 360 : 0))
                    .animation(.linear(duration: 8.0).repeatForever(autoreverses: false), value: isAnimatingRing)

                Circle()
                    .stroke(
                        XiangqiTheme.cardSelectedBorder.opacity(0.45),
                        style: StrokeStyle(lineWidth: 1.5, dash: [5, 4])
                    )
                    .frame(width: 82, height: 82)
                    .rotationEffect(.degrees(isAnimatingRing ? -360 : 0))
                    .animation(.linear(duration: 16.0).repeatForever(autoreverses: false), value: isAnimatingRing)

                MiniPieceToken(character: "帅", isRed: true, size: 58)
            }
            .padding(.top, 8)

            VStack(spacing: 8) {
                Text("已创建房间 · 执红先手")
                    .font(.system(size: 13.5, weight: .semibold))
                    .foregroundStyle(XiangqiTheme.vermilion)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 6)
                    .background(
                        Capsule().fill(XiangqiTheme.parchmentTint)
                    )

                HStack(spacing: 5) {
                    Image(systemName: "clock")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(XiangqiTheme.boardLineColor)
                    Text(onlineVM.activeTimeControl.summaryText)
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundStyle(XiangqiTheme.inkPrimary)
                }
                .padding(.horizontal, 13)
                .padding(.vertical, 5)
                .background(
                    Capsule()
                        .fill(XiangqiTheme.cardBackground)
                        .overlay(Capsule().stroke(XiangqiTheme.cardSelectedBorder.opacity(0.55), lineWidth: 1))
                )
            }

            VStack(spacing: 6) {
                Text("房间号")
                    .font(.system(size: 14))
                    .foregroundStyle(XiangqiTheme.inkSecondary)

                Text(onlineVM.roomCode.isEmpty ? "----" : onlineVM.roomCode)
                    .font(.system(size: 46, weight: .heavy, design: .rounded))
                    .foregroundStyle(XiangqiTheme.vermilion)
                    .tracking(6)
            }

            Button {
                guard !onlineVM.roomCode.isEmpty else { return }
                UIPasteboard.general.string = onlineVM.roomCode
                SoundHapticManager.shared.play(
                    .select,
                    soundEnabled: onlineVM.ratingStore.soundEnabled,
                    hapticsEnabled: onlineVM.ratingStore.hapticsEnabled
                )
                copiedRoomCode = true
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.8) {
                    copiedRoomCode = false
                }
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: copiedRoomCode ? "checkmark.circle.fill" : "doc.on.doc")
                        .font(.system(size: 13.5))
                        .foregroundStyle(copiedRoomCode ? XiangqiTheme.jadeGreen : XiangqiTheme.boardLineColor)
                    Text(copiedRoomCode ? "已复制房号" : "复制房号")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(XiangqiTheme.inkPrimary)
                }
                .padding(.horizontal, 18)
                .padding(.vertical, 9)
                .background(
                    Capsule()
                        .fill(XiangqiTheme.parchmentTint)
                        .overlay(Capsule().stroke(XiangqiTheme.cardSelectedBorder.opacity(0.6), lineWidth: 1))
                )
            }
            .buttonStyle(.plain)

            VStack(spacing: 6) {
                Text("等待好友加入中...")
                    .font(.system(size: 17, weight: .bold))
                    .foregroundStyle(XiangqiTheme.inkPrimary)

                Text("请将 4 位房间号发送给好友，对方加入后将自动开局")
                    .font(.system(size: 13))
                    .foregroundStyle(XiangqiTheme.inkSecondary)
                    .multilineTextAlignment(.center)
                    .lineSpacing(3)
            }
            .padding(.top, 4)

            Button {
                onlineVM.cancelWaitingAndLeave()
                onCancel()
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "xmark.circle")
                        .font(.system(size: 15))
                    Text("取消等待")
                        .font(.system(size: 15.5, weight: .semibold))
                }
                .foregroundStyle(XiangqiTheme.vermilion)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 13)
                .background(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(XiangqiTheme.cardBackground)
                        .overlay(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .stroke(XiangqiTheme.vermilion.opacity(0.5), lineWidth: 1.2)
                        )
                )
            }
            .buttonStyle(.plain)
            .padding(.top, 6)
        }
        .padding(.horizontal, 22)
        .padding(.vertical, 26)
        .background(
            ChineseFramedCardBackground(
                fillColor: XiangqiTheme.cardBackground,
                borderColor: XiangqiTheme.cardSelectedBorder,
                cornerRadius: 18
            )
        )
    }
}
