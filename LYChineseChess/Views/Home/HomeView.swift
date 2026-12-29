import SwiftUI

/// 页面 3：人机对战配置页（难度选择与执子先手选择）
public struct HomeView: View {
    @ObservedObject var ratingStore: RatingStore
    @Binding var selectedDifficulty: AIDifficulty
    @Binding var selectedSide: PieceColor

    let onBack: () -> Void
    let onOpenStats: () -> Void
    let onStartGame: () -> Void

    private var recommendedDifficulty: AIDifficulty {
        AIDifficulty.recommended(for: ratingStore.currentElo)
    }

    public var body: some View {
        ZStack {
            RicePaperBackground(showBambooAccents: true)

            VStack(spacing: 0) {
                ScrollView(.vertical, showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 18) {
                        headerSection
                        currentLevelCard
                        difficultySection
                        sideSelectionSection
                        startButtonSection
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 10)
                    .padding(.bottom, 12)
                    .frame(maxWidth: 560)
                    .frame(maxWidth: .infinity)
                }
            }
        }
        .navigationBarBackButtonHidden(true)
        .toolbar(.hidden, for: .navigationBar)
    }

    // MARK: - 顶部返回、标题与朱红印章

    private var headerSection: some View {
        HStack(alignment: .top, spacing: 12) {
            CircleBackButton(action: onBack)
                .padding(.top, 4)

            VStack(alignment: .leading, spacing: 4) {
                HStack(alignment: .center, spacing: 10) {
                    Text("中国象棋")
                        .font(XiangqiTheme.displayTitleFont(size: 30))
                        .foregroundStyle(XiangqiTheme.inkPrimary)
                        .tracking(2)

                    XiangqiRedSeal()
                }

                Text("人机对战 · 水平测试")
                    .font(.system(size: 13.5, weight: .medium))
                    .foregroundStyle(XiangqiTheme.inkSecondary)
                    .tracking(1)
            }

            Spacer()
        }
        .padding(.top, 2)
    }

    // MARK: - 当前水平卡片（点击进入「水平评估与战绩」）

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

    // MARK: - 三档难度选择卡片

    private var difficultySection: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionTitle("选择对弈难度")

            VStack(spacing: 10) {
                ForEach(AIDifficulty.allCases) { diff in
                    DifficultyOptionCard(
                        difficulty: diff,
                        isSelected: selectedDifficulty == diff,
                        isRecommended: recommendedDifficulty == diff
                    ) {
                        withAnimation(.easeInOut(duration: 0.18)) {
                            selectedDifficulty = diff
                        }
                        SoundHapticManager.shared.play(
                            .select,
                            soundEnabled: ratingStore.soundEnabled,
                            hapticsEnabled: ratingStore.hapticsEnabled
                        )
                    }
                }
            }
        }
    }

    // MARK: - 执子先手选择

    private var sideSelectionSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionTitle("选择执子先手")

            HStack(spacing: 12) {
                SideOptionCard(
                    title: "执红先手",
                    subtitle: "红棋先行，掌握主动",
                    pieceChar: "帅",
                    isRed: true,
                    isSelected: selectedSide == .red
                ) {
                    withAnimation(.easeInOut(duration: 0.18)) {
                        selectedSide = .red
                    }
                    SoundHapticManager.shared.play(
                        .select,
                        soundEnabled: ratingStore.soundEnabled,
                        hapticsEnabled: ratingStore.hapticsEnabled
                    )
                }

                SideOptionCard(
                    title: "执黑后手",
                    subtitle: "黑棋后发，见招拆招",
                    pieceChar: "将",
                    isRed: false,
                    isSelected: selectedSide == .black
                ) {
                    withAnimation(.easeInOut(duration: 0.18)) {
                        selectedSide = .black
                    }
                    SoundHapticManager.shared.play(
                        .select,
                        soundEnabled: ratingStore.soundEnabled,
                        hapticsEnabled: ratingStore.hapticsEnabled
                    )
                }
            }
        }
    }

    // MARK: - 开始对弈主按钮

    private var startButtonSection: some View {
        VStack(spacing: 10) {
            Button(action: onStartGame) {
                HStack(spacing: 8) {
                    Image(systemName: "checkerboard.rectangle")
                        .font(.system(size: 17, weight: .semibold))
                    Text("开始对弈")
                        .font(.system(size: 18, weight: .bold))
                        .tracking(2)
                }
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 15)
                .background(
                    LinearGradient(
                        colors: [
                            Color(red: 0.773, green: 0.243, blue: 0.173),
                            XiangqiTheme.vermilionDark
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                .shadow(color: XiangqiTheme.vermilion.opacity(0.32), radius: 10, x: 0, y: 5)
            }
            .buttonStyle(.plain)

            Text("对局结果将计入 Elo 评分，评估真实棋力")
                .font(.system(size: 12.5))
                .foregroundStyle(XiangqiTheme.inkSecondary)
                .frame(maxWidth: .infinity)
        }
        .padding(.top, 4)
    }

    private func sectionTitle(_ title: String) -> some View {
        HStack {
            Text(title)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(XiangqiTheme.inkPrimary)
            Spacer()
            Rectangle()
                .fill(XiangqiTheme.cardBorder.opacity(0.75))
                .frame(width: 24, height: 1)
        }
    }
}

// MARK: - 难度卡片组件

private struct DifficultyOptionCard: View {
    let difficulty: AIDifficulty
    let isSelected: Bool
    let isRecommended: Bool
    let action: () -> Void

    private var litCount: Int {
        switch difficulty {
        case .easy:   return 1
        case .medium: return 2
        case .hard:   return 3
        case .master: return 4
        }
    }

    var body: some View {
        Button(action: action) {
            HStack(alignment: .center, spacing: 10) {
                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 7) {
                        Text(difficulty.title)
                            .font(.system(size: 17.5, weight: .bold))
                            .foregroundStyle(XiangqiTheme.inkPrimary)

                        Text(difficulty.subtitle)
                            .font(.system(size: 11.5, weight: .medium))
                            .foregroundStyle(XiangqiTheme.inkSecondary)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 3)
                            .background(
                                Capsule()
                                    .fill(XiangqiTheme.parchmentTint)
                            )

                        if isRecommended {
                            Text("推荐/当前水平")
                                .font(.system(size: 10.5, weight: .semibold))
                                .foregroundStyle(.white)
                                .padding(.horizontal, 7)
                                .padding(.vertical, 3)
                                .background(
                                    Capsule()
                                        .fill(XiangqiTheme.cardSelectedBorder)
                                )
                        }
                    }

                    Text(difficulty.cardDescription)
                        .font(.system(size: 12.5))
                        .foregroundStyle(XiangqiTheme.inkSecondary)
                        .lineLimit(1)
                }

                Spacer(minLength: 4)

                HStack(spacing: 4) {
                    MiniPieceToken(character: "车", isRed: true, size: 21, dimmed: litCount < 1)
                    MiniPieceToken(character: "马", isRed: true, size: 21, dimmed: litCount < 2)
                    MiniPieceToken(character: "炮", isRed: true, size: 21, dimmed: litCount < 3)
                    MiniPieceToken(character: "帅", isRed: true, size: 21, dimmed: litCount < 4)
                }
            }
            .padding(.horizontal, 15)
            .padding(.vertical, 13)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(isSelected ? XiangqiTheme.cardSelectedFill : XiangqiTheme.cardBackground)
                    .overlay(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .stroke(
                                isSelected ? XiangqiTheme.cardSelectedBorder : XiangqiTheme.cardBorder,
                                lineWidth: isSelected ? 1.8 : 1.0
                            )
                    )
                    .shadow(
                        color: Color(red: 0.42, green: 0.30, blue: 0.14).opacity(isSelected ? 0.12 : 0.05),
                        radius: isSelected ? 8 : 4,
                        x: 0,
                        y: 2
                    )
            )
        }
        .buttonStyle(.plain)
    }
}

// MARK: - 执子先手卡片组件

private struct SideOptionCard: View {
    let title: String
    let subtitle: String
    let pieceChar: String
    let isRed: Bool
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                ZStack {
                    Circle()
                        .fill(isRed ? XiangqiTheme.vermilion : XiangqiTheme.blackPieceText)
                        .frame(width: 34, height: 34)
                        .overlay(
                            Circle()
                                .inset(by: 2.5)
                                .stroke(Color.white.opacity(0.42), lineWidth: 1)
                        )
                    Text(pieceChar)
                        .font(XiangqiTheme.pieceFont(size: 18))
                        .foregroundStyle(.white)
                }

                VStack(alignment: .leading, spacing: 3) {
                    Text(title)
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(isRed ? XiangqiTheme.vermilion : XiangqiTheme.inkPrimary)
                    Text(subtitle)
                        .font(.system(size: 11))
                        .foregroundStyle(XiangqiTheme.inkSecondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)
                }

                Spacer(minLength: 0)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(isSelected ? XiangqiTheme.cardSelectedFill : XiangqiTheme.cardBackground)
                    .overlay(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .stroke(
                                isSelected ? XiangqiTheme.cardSelectedBorder : XiangqiTheme.cardBorder,
                                lineWidth: isSelected ? 1.8 : 1.0
                            )
                    )
                    .shadow(
                        color: Color(red: 0.42, green: 0.30, blue: 0.14).opacity(isSelected ? 0.11 : 0.04),
                        radius: 5,
                        x: 0,
                        y: 2
                    )
            )
        }
        .buttonStyle(.plain)
    }
}
