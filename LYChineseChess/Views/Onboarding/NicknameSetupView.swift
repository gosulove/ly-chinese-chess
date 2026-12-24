import SwiftUI

/// 页面 1：首次启动昵称设置页（仅首次打开 App 时出现，永久保存）
public struct NicknameSetupView: View {
    @ObservedObject var ratingStore: RatingStore
    @State private var nicknameInput: String = ""
    @FocusState private var isTextFieldFocused: Bool

    private var trimmedName: String {
        nicknameInput.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var isValidName: Bool {
        !trimmedName.isEmpty && trimmedName.count <= 8
    }

    public init(ratingStore: RatingStore) {
        self.ratingStore = ratingStore
    }

    public var body: some View {
        ZStack {
            RicePaperBackground(showBambooAccents: true)

            VStack(spacing: 0) {
                ScrollView(.vertical, showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 24) {
                        headerSection
                        setupCard
                    }
                    .padding(.horizontal, 22)
                    .padding(.top, 18)
                    .padding(.bottom, 20)
                    .frame(maxWidth: 500)
                    .frame(maxWidth: .infinity)
                }

                SignatureFooterView()
            }
        }
        .onTapGesture {
            isTextFieldFocused = false
        }
    }

    private var headerSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .center, spacing: 10) {
                Text("中国象棋")
                    .font(XiangqiTheme.displayTitleFont(size: 34))
                    .foregroundStyle(XiangqiTheme.inkPrimary)
                    .tracking(2)

                XiangqiRedSeal()
            }

            Text("对弈 · 水平测试")
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(XiangqiTheme.inkSecondary)
                .tracking(1)
        }
        .padding(.top, 6)
    }

    private var setupCard: some View {
        VStack(spacing: 20) {
            // 顶部圆形木质棋盘徽章
            ZStack {
                Circle()
                    .fill(
                        RadialGradient(
                            colors: [XiangqiTheme.pieceWoodLight, XiangqiTheme.pieceWoodDark],
                            center: .init(x: 0.35, y: 0.3),
                            startRadius: 6,
                            endRadius: 56
                        )
                    )
                    .frame(width: 96, height: 96)
                    .overlay(
                        Circle().stroke(XiangqiTheme.pieceRim.opacity(0.85), lineWidth: 2)
                    )
                    .overlay(
                        Circle()
                            .inset(by: 7)
                            .stroke(XiangqiTheme.boardLineColor.opacity(0.28), lineWidth: 1)
                    )
                    .shadow(color: Color(red: 0.40, green: 0.28, blue: 0.12).opacity(0.18), radius: 10, x: 0, y: 5)

                VStack(spacing: 2) {
                    Image(systemName: "paintbrush.pointed.fill")
                        .font(.system(size: 20, weight: .medium))
                        .foregroundStyle(XiangqiTheme.boardLineColor)
                    MiniPieceToken(character: "帅", isRed: true, size: 36)
                }
            }
            .padding(.top, 8)

            VStack(spacing: 8) {
                Text("欢迎来到中国象棋")
                    .font(XiangqiTheme.displayTitleFont(size: 24))
                    .foregroundStyle(XiangqiTheme.inkPrimary)

                Text("首次开启请设置您的对局昵称，\n设置后将永久保存")
                    .font(.system(size: 14))
                    .foregroundStyle(XiangqiTheme.inkSecondary)
                    .multilineTextAlignment(.center)
                    .lineSpacing(4)
            }

            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    TextField("请输入您的昵称（1~8个字）", text: $nicknameInput)
                        .font(.system(size: 16, weight: .medium))
                        .foregroundStyle(XiangqiTheme.inkPrimary)
                        .focused($isTextFieldFocused)
                        .submitLabel(.done)
                        .onChange(of: nicknameInput) { _, newValue in
                            if newValue.count > 8 {
                                nicknameInput = String(newValue.prefix(8))
                            }
                        }
                        .onSubmit {
                            submitNickname()
                        }

                    Text("\(trimmedName.count)/8")
                        .font(.system(size: 12, design: .monospaced))
                        .foregroundStyle(XiangqiTheme.inkTertiary)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 13)
                .background(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(XiangqiTheme.cardBackground)
                        .overlay(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .stroke(
                                    isTextFieldFocused ? XiangqiTheme.cardSelectedBorder : XiangqiTheme.cardBorder,
                                    lineWidth: isTextFieldFocused ? 1.8 : 1.2
                                )
                        )
                )

                HStack(spacing: 5) {
                    Image(systemName: "lightbulb.fill")
                        .font(.system(size: 11.5))
                        .foregroundStyle(XiangqiTheme.goldAccent)
                    Text("将在人机对战与好友切磋中展示")
                        .font(.system(size: 12))
                        .foregroundStyle(XiangqiTheme.inkSecondary)
                }
                .padding(.horizontal, 2)
            }

            Button(action: submitNickname) {
                HStack(spacing: 8) {
                    Spacer()
                    Text("进入游戏")
                        .font(.system(size: 17, weight: .bold))
                        .tracking(1.5)
                    Image(systemName: "arrow.right")
                        .font(.system(size: 15, weight: .bold))
                    Spacer()
                }
                .foregroundStyle(.white)
                .padding(.vertical, 14)
                .background(
                    LinearGradient(
                        colors: isValidName
                            ? [Color(red: 0.784, green: 0.251, blue: 0.173), XiangqiTheme.vermilionDark]
                            : [XiangqiTheme.inkTertiary.opacity(0.55), XiangqiTheme.inkTertiary.opacity(0.45)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
                .shadow(
                    color: isValidName ? XiangqiTheme.vermilion.opacity(0.28) : .clear,
                    radius: 8,
                    x: 0,
                    y: 4
                )
            }
            .buttonStyle(.plain)
            .disabled(!isValidName)
            .padding(.top, 4)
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

    private func submitNickname() {
        guard isValidName else { return }
        isTextFieldFocused = false
        SoundHapticManager.shared.play(
            .move,
            soundEnabled: ratingStore.soundEnabled,
            hapticsEnabled: ratingStore.hapticsEnabled
        )
        withAnimation(.easeInOut(duration: 0.25)) {
            _ = ratingStore.saveInitialNickname(trimmedName)
        }
    }
}
