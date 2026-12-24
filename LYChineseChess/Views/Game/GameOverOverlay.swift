import SwiftUI

/// 对局终局结算浮层（暖宣纸风格，展示胜负结果、终局方式与 Elo 积分增减）
public struct GameOverOverlay: View {
    let record: MatchRecord
    let onPlayAgain: () -> Void
    let onOpenStats: () -> Void
    let onBackHome: () -> Void
    let onClose: () -> Void

    private var headlineText: String {
        switch record.result {
        case .win:  return "恭喜获胜"
        case .loss: return "惜败一局"
        case .draw: return "握手言和"
        }
    }

    private var accentColor: Color {
        switch record.result {
        case .win:  return XiangqiTheme.jadeGreen
        case .loss: return XiangqiTheme.vermilion
        case .draw: return XiangqiTheme.goldAccent
        }
    }

    private var symbolName: String {
        switch record.result {
        case .win:  return "crown.fill"
        case .loss: return "flag.fill"
        case .draw: return "hands.clap.fill"
        }
    }

    private var deltaText: String {
        if record.eloDelta > 0 {
            return "+\(record.eloDelta)"
        } else if record.eloDelta < 0 {
            return "\(record.eloDelta)"
        } else {
            return "+0"
        }
    }

    private var currentRank: RankTier {
        RankTier.tier(for: record.eloAfter)
    }

    public var body: some View {
        ZStack {
            Color(red: 0.20, green: 0.16, blue: 0.11)
                .opacity(0.32)
                .ignoresSafeArea()

            VStack(spacing: 18) {
                // 顶部结果徽章
                VStack(spacing: 10) {
                    ZStack {
                        Circle()
                            .fill(accentColor.opacity(0.14))
                            .frame(width: 64, height: 64)
                        Image(systemName: symbolName)
                            .font(.system(size: 28, weight: .semibold))
                            .foregroundStyle(accentColor)
                    }

                    Text(headlineText)
                        .font(XiangqiTheme.displayTitleFont(size: 26))
                        .foregroundStyle(XiangqiTheme.inkPrimary)

                    Text("\(record.difficulty.aiDisplayName) · \(record.endReason.title)")
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(XiangqiTheme.inkSecondary)
                }

                // Elo 积分变化卡片
                HStack(spacing: 16) {
                    VStack(spacing: 4) {
                        Text("本次积分")
                            .font(.system(size: 12))
                            .foregroundStyle(XiangqiTheme.inkSecondary)
                        Text(deltaText)
                            .font(.system(size: 24, weight: .bold, design: .rounded))
                            .foregroundStyle(accentColor)
                    }
                    .frame(maxWidth: .infinity)

                    Divider()
                        .frame(height: 36)
                        .overlay(XiangqiTheme.cardBorder)

                    VStack(spacing: 4) {
                        Text("当前 Elo")
                            .font(.system(size: 12))
                            .foregroundStyle(XiangqiTheme.inkSecondary)
                        Text("\(record.eloAfter)")
                            .font(.system(size: 24, weight: .bold, design: .rounded))
                            .foregroundStyle(XiangqiTheme.inkPrimary)
                    }
                    .frame(maxWidth: .infinity)

                    Divider()
                        .frame(height: 36)
                        .overlay(XiangqiTheme.cardBorder)

                    VStack(spacing: 4) {
                        Text("当前段位")
                            .font(.system(size: 12))
                            .foregroundStyle(XiangqiTheme.inkSecondary)
                        Text(currentRank.title)
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(XiangqiTheme.vermilion)
                    }
                    .frame(maxWidth: .infinity)
                }
                .padding(.vertical, 14)
                .padding(.horizontal, 10)
                .background(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(XiangqiTheme.parchmentTint)
                        .overlay(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .stroke(XiangqiTheme.cardBorder, lineWidth: 1)
                        )
                )

                Text("共 \(record.totalRounds) 回合 · 用时 \(GameViewModel.formatClock(record.durationSeconds))")
                    .font(.system(size: 13))
                    .foregroundStyle(XiangqiTheme.inkTertiary)

                // 操作按钮组
                VStack(spacing: 10) {
                    Button(action: onPlayAgain) {
                        Text("再来一局")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 13)
                            .background(
                                LinearGradient(
                                    colors: [XiangqiTheme.vermilion, XiangqiTheme.vermilionDark],
                                    startPoint: .top,
                                    endPoint: .bottom
                                )
                            )
                            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }

                    HStack(spacing: 10) {
                        Button(action: onOpenStats) {
                            Text("查看战绩")
                                .font(.system(size: 15, weight: .medium))
                                .foregroundStyle(XiangqiTheme.inkPrimary)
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
                        }

                        Button(action: onBackHome) {
                            Text("返回首页")
                                .font(.system(size: 15, weight: .medium))
                                .foregroundStyle(XiangqiTheme.inkSecondary)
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
                        }
                    }
                }
            }
            .padding(22)
            .frame(maxWidth: 340)
            .background(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .fill(XiangqiTheme.cardBackground)
                    .overlay(
                        RoundedRectangle(cornerRadius: 20, style: .continuous)
                            .stroke(XiangqiTheme.cardSelectedBorder.opacity(0.65), lineWidth: 1.5)
                    )
                    .shadow(color: Color.black.opacity(0.16), radius: 22, x: 0, y: 10)
            )
            .overlay(alignment: .topTrailing) {
                ModalCloseButton(action: onClose)
                    .padding(14)
            }
            .padding(.horizontal, 24)
        }
    }
}
