import SwiftUI
import UIKit

/// 页面 6：好友切磋大厅（创建房间朱红卡 + 加入房间金棕卡含 4 位独立数字输入框）
public struct OnlineLobbyView: View {
    @ObservedObject var onlineVM: OnlineGameViewModel
    let onBack: () -> Void

    @State private var roomDigits: String = ""
    @State private var copiedBanner: Bool = false
    @FocusState private var isRoomCodeFocused: Bool

    public init(onlineVM: OnlineGameViewModel, onBack: @escaping () -> Void) {
        self.onlineVM = onlineVM
        self.onBack = onBack
    }

    private var digitCharacters: [String] {
        let chars = Array(roomDigits.prefix(4))
        return (0..<4).map { idx in
            idx < chars.count ? String(chars[idx]) : ""
        }
    }

    public var body: some View {
        ZStack {
            RicePaperBackground(showBambooAccents: true)

            VStack(spacing: 0) {
                topBar

                ScrollView(.vertical, showsIndicators: false) {
                    VStack(spacing: 18) {
                        if let errorText = onlineVM.lobbyErrorMessage {
                            HStack(spacing: 8) {
                                Image(systemName: "exclamationmark.circle.fill")
                                    .foregroundStyle(XiangqiTheme.vermilion)
                                Text(errorText)
                                    .font(.system(size: 13, weight: .medium))
                                    .foregroundStyle(XiangqiTheme.vermilion)
                                Spacer()
                            }
                            .padding(.horizontal, 14)
                            .padding(.vertical, 10)
                            .background(
                                RoundedRectangle(cornerRadius: 11, style: .continuous)
                                    .fill(XiangqiTheme.lossBadgeFill)
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 11, style: .continuous)
                                            .stroke(XiangqiTheme.vermilion.opacity(0.35), lineWidth: 1)
                                    )
                            )
                        }

                        createRoomCard
                        joinRoomCard

                        HStack(spacing: 6) {
                            Image(systemName: "iphone.and.ipad")
                                .font(.system(size: 12))
                                .foregroundStyle(XiangqiTheme.inkTertiary)
                            Text("支持 iOS 与 Android 跨平台实时对战")
                                .font(.system(size: 12.5))
                                .foregroundStyle(XiangqiTheme.inkSecondary)
                        }
                        .padding(.top, 4)
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 10)
                    .padding(.bottom, 16)
                    .frame(maxWidth: 540)
                    .frame(maxWidth: .infinity)
                }
            }
        }
        .navigationBarBackButtonHidden(true)
        .toolbar(.hidden, for: .navigationBar)
        .onAppear {
            onlineVM.ensureConnected()
        }
        .onTapGesture {
            isRoomCodeFocused = false
        }
    }

    private var topBar: some View {
        HStack {
            CircleBackButton(action: onBack)

            Spacer()

            Text("好友切磋")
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
        .padding(.vertical, 8)
    }

    // MARK: - 创建房间（朱红卡片）

    private var createRoomCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 8) {
                Image(systemName: "squareshape.split.2x2")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(XiangqiTheme.vermilion)
                Text("创建房间")
                    .font(XiangqiTheme.displayTitleFont(size: 20))
                    .foregroundStyle(XiangqiTheme.inkPrimary)
            }

            Text("自定义局时与步时，执红先手等待好友加入")
                .font(.system(size: 13.5))
                .foregroundStyle(XiangqiTheme.inkSecondary)

            // 局时（总时间）与步时（每步）胶囊单选
            VStack(alignment: .leading, spacing: 10) {
                timeControlSelectorRow(
                    title: "局时（总时间）",
                    options: OnlineTimeControl.totalPresets,
                    selectedValue: onlineVM.selectedTimeControl.totalTimeSeconds,
                    labelFor: OnlineTimeControl.totalLabel(for:)
                ) { seconds in
                    onlineVM.selectTotalTime(seconds)
                }

                timeControlSelectorRow(
                    title: "步时（每步）",
                    options: OnlineTimeControl.movePresets,
                    selectedValue: onlineVM.selectedTimeControl.moveTimeSeconds,
                    labelFor: OnlineTimeControl.moveLabel(for:)
                ) { seconds in
                    onlineVM.selectMoveTime(seconds)
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 11)
            .background(
                RoundedRectangle(cornerRadius: 13, style: .continuous)
                    .fill(XiangqiTheme.parchmentTint.opacity(0.85))
                    .overlay(
                        RoundedRectangle(cornerRadius: 13, style: .continuous)
                            .stroke(XiangqiTheme.cardBorder, lineWidth: 1)
                    )
            )

            // 房间号展示/预览胶囊
            HStack {
                if onlineVM.roomCode.isEmpty {
                    Text("我的房间号：")
                        .font(.system(size: 14.5))
                        .foregroundStyle(XiangqiTheme.inkSecondary)
                    Text("----")
                        .font(.system(size: 22, weight: .bold, design: .rounded))
                        .foregroundStyle(XiangqiTheme.vermilion.opacity(0.45))
                        .tracking(4)
                } else {
                    Text("我的房间号：")
                        .font(.system(size: 14.5))
                        .foregroundStyle(XiangqiTheme.inkSecondary)
                    Text(onlineVM.roomCode)
                        .font(.system(size: 24, weight: .bold, design: .rounded))
                        .foregroundStyle(XiangqiTheme.vermilion)
                        .tracking(2)
                }

                Spacer()

                Button {
                    guard !onlineVM.roomCode.isEmpty else { return }
                    UIPasteboard.general.string = onlineVM.roomCode
                    copiedBanner = true
                    DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                        copiedBanner = false
                    }
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: copiedBanner ? "checkmark" : "doc.on.doc")
                            .font(.system(size: 12))
                        Text(copiedBanner ? "已复制" : "复制")
                            .font(.system(size: 12.5, weight: .medium))
                    }
                    .foregroundStyle(onlineVM.roomCode.isEmpty ? XiangqiTheme.inkTertiary : XiangqiTheme.inkPrimary)
                    .padding(.horizontal, 11)
                    .padding(.vertical, 6)
                    .background(
                        Capsule()
                            .fill(XiangqiTheme.cardBackground)
                            .overlay(Capsule().stroke(XiangqiTheme.cardBorder, lineWidth: 1))
                    )
                }
                .buttonStyle(.plain)
                .disabled(onlineVM.roomCode.isEmpty)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 11)
            .background(
                Capsule()
                    .fill(XiangqiTheme.parchmentTint)
                    .overlay(Capsule().stroke(XiangqiTheme.cardBorder, lineWidth: 1))
            )

            Button {
                isRoomCodeFocused = false
                onlineVM.createRoom()
            } label: {
                HStack(spacing: 8) {
                    if onlineVM.isSubmittingRoomAction && onlineVM.mySide == .red {
                        ProgressView()
                            .tint(.white)
                            .scaleEffect(0.85)
                    } else {
                        Image(systemName: "plus.circle.fill")
                            .font(.system(size: 16))
                    }
                    Text("创建房间并等待")
                        .font(.system(size: 16, weight: .bold))
                }
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 13)
                .background(
                    LinearGradient(
                        colors: [Color(red: 0.784, green: 0.251, blue: 0.173), XiangqiTheme.vermilionDark],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                .shadow(color: XiangqiTheme.vermilion.opacity(0.24), radius: 6, x: 0, y: 3)
            }
            .buttonStyle(.plain)
            .disabled(onlineVM.isSubmittingRoomAction)
        }
        .padding(20)
        .background(
            ChineseFramedCardBackground(
                fillColor: XiangqiTheme.cardBlushFill.opacity(0.75),
                borderColor: XiangqiTheme.vermilion.opacity(0.85),
                cornerRadius: 18
            )
        )
    }

    private func timeControlSelectorRow(
        title: String,
        options: [Int],
        selectedValue: Int,
        labelFor: @escaping (Int) -> String,
        onSelect: @escaping (Int) -> Void
    ) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(XiangqiTheme.inkSecondary)

            HStack(spacing: 6) {
                ForEach(options, id: \.self) { option in
                    let isSelected = (option == selectedValue)
                    Button {
                        onSelect(option)
                    } label: {
                        Text(labelFor(option))
                            .font(.system(size: 12, weight: isSelected ? .bold : .medium))
                            .foregroundStyle(isSelected ? .white : XiangqiTheme.inkPrimary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.82)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 6.5)
                            .background(
                                Capsule()
                                    .fill(isSelected ? XiangqiTheme.vermilion : XiangqiTheme.cardBackground)
                                    .overlay(
                                        Capsule()
                                            .stroke(
                                                isSelected ? XiangqiTheme.vermilionDark : XiangqiTheme.cardBorder,
                                                lineWidth: 1
                                            )
                                    )
                            )
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    // MARK: - 加入房间（金棕卡片，4 位独立数字输入框）

    private var joinRoomCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 8) {
                MiniPieceToken(character: "将", isRed: false, size: 26)
                Text("加入房间")
                    .font(XiangqiTheme.displayTitleFont(size: 20))
                    .foregroundStyle(XiangqiTheme.inkPrimary)
            }

            Text("输入好友发来的 4 位房间号，执黑后手开局")
                .font(.system(size: 13.5))
                .foregroundStyle(XiangqiTheme.inkSecondary)

            // 4 个独立数字框（底层透明数字输入框承接键盘/粘贴/退格，体验流畅零跳动）
            ZStack {
                TextField("", text: $roomDigits)
                    .keyboardType(.numberPad)
                    .textContentType(.oneTimeCode)
                    .focused($isRoomCodeFocused)
                    .frame(width: 1, height: 1)
                    .opacity(0.01)
                    .onChange(of: roomDigits) { _, newVal in
                        let filtered = String(newVal.filter(\.isNumber).prefix(4))
                        if filtered != newVal {
                            roomDigits = filtered
                        }
                    }

                HStack(spacing: 12) {
                    ForEach(0..<4, id: \.self) { idx in
                        let digit = digitCharacters[idx]
                        let isActiveSlot = isRoomCodeFocused && (idx == min(roomDigits.count, 3))

                        ZStack {
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .fill(XiangqiTheme.parchmentTint.opacity(0.75))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                                        .stroke(
                                            isActiveSlot ? XiangqiTheme.cardSelectedBorder : XiangqiTheme.cardBorder,
                                            lineWidth: isActiveSlot ? 2.0 : 1.2
                                        )
                                )

                            if digit.isEmpty {
                                RoundedRectangle(cornerRadius: 1)
                                    .fill(XiangqiTheme.cardSelectedBorder.opacity(0.45))
                                    .frame(width: 14, height: 2)
                                    .offset(y: 12)
                            } else {
                                Text(digit)
                                    .font(.system(size: 26, weight: .bold, design: .rounded))
                                    .foregroundStyle(XiangqiTheme.inkPrimary)
                            }
                        }
                        .frame(maxWidth: .infinity)
                        .frame(height: 60)
                    }
                }
                .contentShape(Rectangle())
                .onTapGesture {
                    isRoomCodeFocused = true
                }
            }

            Button {
                isRoomCodeFocused = false
                onlineVM.joinRoom(code: roomDigits)
            } label: {
                HStack(spacing: 8) {
                    if onlineVM.isSubmittingRoomAction && onlineVM.mySide == .black {
                        ProgressView()
                            .tint(.white)
                            .scaleEffect(0.85)
                    } else {
                        Image(systemName: "arrow.right.square.fill")
                            .font(.system(size: 16))
                    }
                    Text("加入房间")
                        .font(.system(size: 16, weight: .bold))
                }
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 13)
                .background(
                    LinearGradient(
                        colors: roomDigits.count == 4
                            ? [Color(red: 0.808, green: 0.608, blue: 0.341), Color(red: 0.722, green: 0.510, blue: 0.243)]
                            : [XiangqiTheme.cardSelectedBorder.opacity(0.55), XiangqiTheme.cardSelectedBorder.opacity(0.45)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            }
            .buttonStyle(.plain)
            .disabled(roomDigits.count != 4 || onlineVM.isSubmittingRoomAction)
        }
        .padding(20)
        .background(
            ChineseFramedCardBackground(
                fillColor: XiangqiTheme.cardBackground,
                borderColor: XiangqiTheme.cardSelectedBorder,
                cornerRadius: 18
            )
        )
    }
}
