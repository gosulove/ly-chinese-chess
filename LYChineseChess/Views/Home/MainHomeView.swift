import SwiftUI

/// 页面 2：App 首页（双模式入口：人机对战 + 好友切磋）
public struct MainHomeView: View {
    @ObservedObject var ratingStore: RatingStore

    let onOpenStats: () -> Void
    let onOpenAISetup: () -> Void
    let onOpenOnlineLobby: () -> Void

    public init(
        ratingStore: RatingStore,
        onOpenStats: @escaping () -> Void,
        onOpenAISetup: @escaping () -> Void,
        onOpenOnlineLobby: @escaping () -> Void
    ) {
        self.ratingStore = ratingStore
        self.onOpenStats = onOpenStats
        self.onOpenAISetup = onOpenAISetup
        self.onOpenOnlineLobby = onOpenOnlineLobby
    }

    public var body: some View {
        ZStack {
            RicePaperBackground(showBambooAccents: true)

            VStack(spacing: 0) {
                ScrollView(.vertical, showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 20) {
                        headerSection
                        currentLevelCard
                        aiModeCard
                        friendModeCard
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 16)
                    .padding(.bottom, 16)
                    .frame(maxWidth: 560)
                    .frame(maxWidth: .infinity)
                }

                SignatureFooterView()
            }
        }
        .toolbar(.hidden, for: .navigationBar)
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
        .padding(.top, 4)
    }

    private var currentLevelCard: some View {
        Button(action: onOpenStats) {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 7) {
                    Text("当前水平：\(ratingStore.rankTier.title) · Elo \(ratingStore.currentElo)")
                        .font(.system(size: 16.5, weight: .bold))
                        .foregroundStyle(XiangqiTheme.inkPrimary)

                    HStack(spacing: 6) {
                        Image(systemName: "rosette")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(XiangqiTheme.goldAccent)

                        Text(statsSummaryLine)
                            .font(.system(size: 13))
                            .foregroundStyle(XiangqiTheme.inkSecondary)
                            .lineLimit(1)
                    }
                }

                Spacer(minLength: 4)

                Image(systemName: "chevron.right")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(XiangqiTheme.cardSelectedBorder)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
            .background(
                ZStack {
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(XiangqiTheme.parchmentTint)
                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                        .stroke(XiangqiTheme.cardSelectedBorder.opacity(0.45), lineWidth: 1)
                        .padding(4)
                }
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .stroke(XiangqiTheme.cardBorder, lineWidth: 1)
                )
                .shadow(color: Color(red: 0.45, green: 0.34, blue: 0.18).opacity(0.08), radius: 8, x: 0, y: 3)
            )
        }
        .buttonStyle(.plain)
    }

    private var statsSummaryLine: String {
        if ratingStore.totalGames == 0 {
            return "尚未对局 · 点击查看段位与战绩详情"
        }
        var line = "胜率 \(ratingStore.overallWinRateText) · 总对局 \(ratingStore.totalGames)场 · 胜 \(ratingStore.totalWins) 负 \(ratingStore.totalLosses)"
        if ratingStore.totalDraws > 0 {
            line += " 和 \(ratingStore.totalDraws)"
        }
        return line
    }

    /// 醒目大卡 1：人机对战（金棕色边框）
    private var aiModeCard: some View {
        Button {
            SoundHapticManager.shared.play(
                .select,
                soundEnabled: ratingStore.soundEnabled,
                hapticsEnabled: ratingStore.hapticsEnabled
            )
            onOpenAISetup()
        } label: {
            HStack(spacing: 16) {
                // 左侧棋盘与 AI 徽标
                ZStack {
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [XiangqiTheme.bambooBoardTop, XiangqiTheme.bambooBoardBottom],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .frame(width: 68, height: 68)
                        .overlay(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .stroke(XiangqiTheme.boardOuterGroove.opacity(0.6), lineWidth: 1.2)
                        )

                    MiniPieceToken(character: "帅", isRed: true, size: 36)
                        .offset(x: -10, y: 8)

                    ZStack {
                        Circle()
                            .fill(XiangqiTheme.pieceWoodLight)
                            .overlay(Circle().stroke(XiangqiTheme.pieceRim, lineWidth: 1))
                            .frame(width: 30, height: 30)
                        Image(systemName: "cpu")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(XiangqiTheme.boardLineColor)
                    }
                    .offset(x: 14, y: -12)
                }

                VStack(alignment: .leading, spacing: 7) {
                    Text("人机对战")
                        .font(XiangqiTheme.displayTitleFont(size: 22))
                        .foregroundStyle(XiangqiTheme.inkPrimary)

                    Text("初级 · 中级 · 高级三档 AI，计入 Elo 水平评估")
                        .font(.system(size: 13))
                        .foregroundStyle(XiangqiTheme.inkSecondary)
                        .lineSpacing(3)
                        .fixedSize(horizontal: false, vertical: true)

                    Text("单人挑战 · 离线可玩")
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(XiangqiTheme.boardLineColor)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(
                            Capsule().fill(XiangqiTheme.parchmentTint)
                        )
                        .padding(.top, 2)
                }

                Spacer(minLength: 4)

                ZStack {
                    Circle()
                        .fill(XiangqiTheme.parchmentTint)
                        .frame(width: 32, height: 32)
                    Image(systemName: "chevron.right")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(XiangqiTheme.cardSelectedBorder)
                }
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 22)
            .background(
                ChineseFramedCardBackground(
                    fillColor: XiangqiTheme.cardBackground,
                    borderColor: XiangqiTheme.cardSelectedBorder,
                    cornerRadius: 18
                )
            )
        }
        .buttonStyle(.plain)
    }

    /// 醒目大卡 2：好友切磋（朱红色边框）
    private var friendModeCard: some View {
        Button {
            SoundHapticManager.shared.play(
                .select,
                soundEnabled: ratingStore.soundEnabled,
                hapticsEnabled: ratingStore.hapticsEnabled
            )
            onOpenOnlineLobby()
        } label: {
            HStack(spacing: 16) {
                // 左侧红黑双子联机徽标
                ZStack {
                    Circle()
                        .fill(XiangqiTheme.vermilion.opacity(0.08))
                        .frame(width: 68, height: 68)

                    Image(systemName: "wifi")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(XiangqiTheme.vermilion)
                        .offset(y: -22)

                    HStack(spacing: -6) {
                        MiniPieceToken(character: "帅", isRed: true, size: 34)
                        MiniPieceToken(character: "将", isRed: false, size: 34)
                    }
                    .offset(y: 4)
                }

                VStack(alignment: .leading, spacing: 7) {
                    Text("好友切磋")
                        .font(XiangqiTheme.displayTitleFont(size: 22))
                        .foregroundStyle(XiangqiTheme.inkPrimary)

                    Text("创建房间或输入房号，跨平台实时联机对弈")
                        .font(.system(size: 13))
                        .foregroundStyle(XiangqiTheme.inkSecondary)
                        .lineSpacing(3)
                        .fixedSize(horizontal: false, vertical: true)

                    Text("远程联机 · 跨平台对战")
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(XiangqiTheme.vermilion)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(
                            Capsule().fill(XiangqiTheme.lossBadgeFill)
                        )
                        .padding(.top, 2)
                }

                Spacer(minLength: 4)

                ZStack {
                    Circle()
                        .fill(XiangqiTheme.lossBadgeFill)
                        .frame(width: 32, height: 32)
                    Image(systemName: "chevron.right")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(XiangqiTheme.vermilion)
                }
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 22)
            .background(
                ChineseFramedCardBackground(
                    fillColor: XiangqiTheme.cardBlushFill,
                    borderColor: XiangqiTheme.vermilion.opacity(0.82),
                    cornerRadius: 18
                )
            )
        }
        .buttonStyle(.plain)
    }
}
