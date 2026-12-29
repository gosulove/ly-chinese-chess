import SwiftUI
import Charts

/// 核心页面 3：水平评估与战绩页（环形 Elo 仪表盘、三档胜率统计、Swift Charts 积分走势、近期对局）
public struct StatsView: View {
    @ObservedObject var ratingStore: RatingStore
    let onBack: () -> Void

    private var trendPoints: [EloTrendPoint] {
        ratingStore.recentEloTrend(limit: 15)
    }

    private var chartYDomain: ClosedRange<Int> {
        let values = trendPoints.map(\.elo)
        let minVal = values.min() ?? 1200
        let maxVal = values.max() ?? 1200
        let lower = max(100, ((minVal - 40) / 50) * 50)
        let upper = max(lower + 100, ((maxVal + 60) / 50) * 50)
        return lower...upper
    }

    public var body: some View {
        ZStack {
            RicePaperBackground(showBambooAccents: false)

            VStack(spacing: 0) {
                topBar

                ScrollView(.vertical, showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 18) {
                        eloGaugeCard
                        difficultyWinRateSection
                        eloTrendChartSection
                        recentMatchesSection
                    }
                    .padding(.horizontal, 18)
                    .padding(.top, 8)
                    .padding(.bottom, 16)
                    .frame(maxWidth: 580)
                    .frame(maxWidth: .infinity)
                }
            }
        }
        .navigationBarBackButtonHidden(true)
        .toolbar(.hidden, for: .navigationBar)
    }

    // MARK: - 顶部导航栏

    private var topBar: some View {
        HStack {
            Button(action: onBack) {
                Image(systemName: "chevron.left")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(XiangqiTheme.goldAccent)
                    .frame(width: 40, height: 36, alignment: .leading)
            }

            Spacer()

            Text("水平评估与战绩")
                .font(XiangqiTheme.displayTitleFont(size: 19))
                .foregroundStyle(XiangqiTheme.inkPrimary)

            Spacer()

            ShareLink(item: ratingStore.shareSummaryText) {
                Image(systemName: "square.and.arrow.up")
                    .font(.system(size: 17, weight: .medium))
                    .foregroundStyle(XiangqiTheme.goldAccent)
                    .frame(width: 40, height: 36, alignment: .trailing)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 6)
    }

    // MARK: - 顶部环形 Elo 仪表盘卡片

    private var eloGaugeCard: some View {
        let tier = ratingStore.rankTier
        let progress = tier.progress(for: ratingStore.currentElo)
        let percentile = RankTier.estimatedPercentile(for: ratingStore.currentElo)

        return VStack(spacing: 16) {
            ZStack {
                // 仪表盘底环
                Circle()
                    .trim(from: 0.14, to: 0.86)
                    .stroke(
                        XiangqiTheme.parchmentTint,
                        style: StrokeStyle(lineWidth: 12, lineCap: .round)
                    )
                    .rotationEffect(.degrees(90))

                // 暖朱红到金棕渐变进度环
                Circle()
                    .trim(from: 0.14, to: 0.14 + 0.72 * max(0.06, progress))
                    .stroke(
                        AngularGradient(
                            gradient: Gradient(colors: [
                                XiangqiTheme.vermilion,
                                Color(red: 0.835, green: 0.420, blue: 0.196),
                                XiangqiTheme.goldAccent
                            ]),
                            center: .center,
                            startAngle: .degrees(135),
                            endAngle: .degrees(405)
                        ),
                        style: StrokeStyle(lineWidth: 12, lineCap: .round)
                    )
                    .rotationEffect(.degrees(90))

                // 中央 Elo 分数与段位胶囊
                VStack(spacing: 4) {
                    Text("Elo 积分")
                        .font(.system(size: 13))
                        .foregroundStyle(XiangqiTheme.inkSecondary)

                    Text("\(ratingStore.currentElo)")
                        .font(.system(size: 38, weight: .bold, design: .rounded))
                        .foregroundStyle(XiangqiTheme.inkPrimary)

                    Text(tier.title)
                        .font(.system(size: 13.5, weight: .semibold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 5)
                        .background(
                            Capsule()
                                .fill(
                                    LinearGradient(
                                        colors: [XiangqiTheme.vermilion, XiangqiTheme.goldAccent],
                                        startPoint: .leading,
                                        endPoint: .trailing
                                    )
                                )
                        )
                        .padding(.top, 2)
                }
                .offset(y: 6)
            }
            .frame(width: 176, height: 176)

            // 下一段位进度说明
            Group {
                if let nextTitle = tier.nextTierTitle, let nextElo = tier.nextTierElo {
                    Text(String(format: "超越 %.1f%% 棋友 · 下一阶段：%@ (%d)", percentile, nextTitle, nextElo))
                } else {
                    Text(String(format: "超越 %.1f%% 棋友 · 已荣登最高段位「棋坛名家」", percentile))
                }
            }
            .font(.system(size: 12.5))
            .foregroundStyle(XiangqiTheme.inkSecondary)
            .multilineTextAlignment(.center)

            Divider()
                .overlay(XiangqiTheme.cardBorder.opacity(0.8))

            // 总对局数与总胜率
            HStack {
                VStack(spacing: 4) {
                    Text("总对局")
                        .font(.system(size: 12.5))
                        .foregroundStyle(XiangqiTheme.inkSecondary)
                    Text("\(ratingStore.totalGames)场")
                        .font(.system(size: 20, weight: .bold, design: .rounded))
                        .foregroundStyle(XiangqiTheme.inkPrimary)
                }
                .frame(maxWidth: .infinity)

                Rectangle()
                    .fill(XiangqiTheme.cardBorder.opacity(0.8))
                    .frame(width: 1, height: 34)

                VStack(spacing: 4) {
                    Text("总胜率")
                        .font(.system(size: 12.5))
                        .foregroundStyle(XiangqiTheme.inkSecondary)
                    Text(ratingStore.overallWinRateText)
                        .font(.system(size: 20, weight: .bold, design: .rounded))
                        .foregroundStyle(XiangqiTheme.inkPrimary)
                }
                .frame(maxWidth: .infinity)
            }
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 20)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(XiangqiTheme.cardBackground)
                .overlay(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .stroke(XiangqiTheme.cardBorder, lineWidth: 1)
                )
                .shadow(color: Color(red: 0.42, green: 0.30, blue: 0.14).opacity(0.07), radius: 10, x: 0, y: 4)
        )
    }

    // MARK: - 四档难度胜率统计（2×2 网格）

    private var difficultyWinRateSection: some View {
        let columns = [
            GridItem(.flexible(), spacing: 10),
            GridItem(.flexible(), spacing: 10)
        ]
        return VStack(alignment: .leading, spacing: 10) {
            Text("难度胜率统计")
                .font(.system(size: 15.5, weight: .semibold))
                .foregroundStyle(XiangqiTheme.inkPrimary)

            LazyVGrid(columns: columns, spacing: 10) {
                ForEach(AIDifficulty.allCases) { diff in
                    let stat = ratingStore.stats(for: diff)
                    DifficultyStatCard(stat: stat)
                }
            }
        }
    }

    // MARK: - 近期 Elo 积分走势折线图（原生 Swift Charts）

    private var eloTrendChartSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("积分走势 (近15局)")
                .font(.system(size: 15.5, weight: .semibold))
                .foregroundStyle(XiangqiTheme.inkPrimary)

            VStack(alignment: .leading, spacing: 8) {
                Chart(trendPoints) { point in
                    AreaMark(
                        x: .value("局次", point.index),
                        yStart: .value("基线", chartYDomain.lowerBound),
                        yEnd: .value("积分", point.elo)
                    )
                    .interpolationMethod(.catmullRom)
                    .foregroundStyle(
                        LinearGradient(
                            colors: [
                                XiangqiTheme.vermilion.opacity(0.24),
                                XiangqiTheme.vermilion.opacity(0.02)
                            ],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )

                    LineMark(
                        x: .value("局次", point.index),
                        y: .value("积分", point.elo)
                    )
                    .interpolationMethod(.catmullRom)
                    .lineStyle(StrokeStyle(lineWidth: 2.6, lineCap: .round))
                    .foregroundStyle(XiangqiTheme.vermilion)

                    if point.id == trendPoints.last?.id {
                        PointMark(
                            x: .value("局次", point.index),
                            y: .value("积分", point.elo)
                        )
                        .symbolSize(52)
                        .foregroundStyle(XiangqiTheme.vermilion)
                        .annotation(position: .top, spacing: 4) {
                            Text("\(point.elo)")
                                .font(.system(size: 11.5, weight: .bold, design: .rounded))
                                .foregroundStyle(XiangqiTheme.vermilion)
                        }
                    }
                }
                .chartYScale(domain: chartYDomain)
                .chartXAxis {
                    AxisMarks(values: .automatic(desiredCount: 6)) { _ in
                        AxisValueLabel()
                            .font(.system(size: 10.5))
                            .foregroundStyle(XiangqiTheme.inkTertiary)
                    }
                }
                .chartYAxis {
                    AxisMarks(position: .leading, values: .automatic(desiredCount: 5)) { _ in
                        AxisGridLine(stroke: StrokeStyle(lineWidth: 0.8, dash: [4, 4]))
                            .foregroundStyle(XiangqiTheme.cardBorder)
                        AxisValueLabel()
                            .font(.system(size: 10.5))
                            .foregroundStyle(XiangqiTheme.inkTertiary)
                    }
                }
                .frame(height: 175)

                if ratingStore.totalGames == 0 {
                    Text("完成首场人机对局后，此处将自动绘制您的 Elo 棋力成长曲线。")
                        .font(.system(size: 12))
                        .foregroundStyle(XiangqiTheme.inkTertiary)
                }
            }
            .padding(14)
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(XiangqiTheme.cardBackground)
                    .overlay(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .stroke(XiangqiTheme.cardBorder, lineWidth: 1)
                    )
            )
        }
    }

    // MARK: - 近期对局记录列表

    private var recentMatchesSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("近期对局")
                .font(.system(size: 15.5, weight: .semibold))
                .foregroundStyle(XiangqiTheme.inkPrimary)

            if ratingStore.history.isEmpty {
                VStack(spacing: 8) {
                    Image(systemName: "scroll")
                        .font(.system(size: 26))
                        .foregroundStyle(XiangqiTheme.cardSelectedBorder.opacity(0.8))
                    Text("暂无历史对局记录")
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(XiangqiTheme.inkSecondary)
                    Text("返回首页开启一场对弈，记录您的棋艺进阶之路")
                        .font(.system(size: 12))
                        .foregroundStyle(XiangqiTheme.inkTertiary)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 26)
                .background(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .fill(XiangqiTheme.cardBackground)
                        .overlay(
                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                .stroke(XiangqiTheme.cardBorder, lineWidth: 1)
                        )
                )
            } else {
                VStack(spacing: 0) {
                    let recent = Array(ratingStore.history.prefix(20))
                    ForEach(Array(recent.enumerated()), id: \.element.id) { idx, record in
                        MatchHistoryRow(record: record)
                        if idx < recent.count - 1 {
                            Divider()
                                .overlay(XiangqiTheme.cardBorder.opacity(0.65))
                                .padding(.horizontal, 14)
                        }
                    }
                }
                .background(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .fill(XiangqiTheme.cardBackground)
                        .overlay(
                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                .stroke(XiangqiTheme.cardBorder, lineWidth: 1)
                        )
                )
            }
        }
    }
}

// MARK: - 单个难度统计卡片

private struct DifficultyStatCard: View {
    let stat: DifficultyStats

    private var ringColor: Color {
        switch stat.difficulty {
        case .easy:   return XiangqiTheme.goldAccent
        case .medium: return XiangqiTheme.vermilion
        case .hard:   return XiangqiTheme.vermilionDark
        case .master: return Color(red: 0.45, green: 0.14, blue: 0.12)
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(stat.difficulty.title)
                    .font(.system(size: 13.5, weight: .medium))
                    .foregroundStyle(XiangqiTheme.inkSecondary)
                Spacer()
                ZStack {
                    Circle()
                        .stroke(XiangqiTheme.parchmentTint, lineWidth: 3.5)
                    Circle()
                        .trim(from: 0, to: max(0.04, stat.winRate))
                        .stroke(ringColor, style: StrokeStyle(lineWidth: 3.5, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                }
                .frame(width: 24, height: 24)
            }

            Text("胜率 \(stat.winRatePercentageText)")
                .font(.system(size: 14.5, weight: .bold))
                .foregroundStyle(XiangqiTheme.inkPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)

            Text(detailLine)
                .font(.system(size: 11.5))
                .foregroundStyle(XiangqiTheme.inkSecondary)
                .lineLimit(1)
        }
        .padding(.horizontal, 11)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(XiangqiTheme.cardBackground)
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .stroke(XiangqiTheme.cardBorder, lineWidth: 1)
                )
        )
    }

    private var detailLine: String {
        if stat.draws > 0 {
            return "\(stat.wins)胜 \(stat.losses)负 \(stat.draws)和"
        }
        return "\(stat.wins)胜 \(stat.losses)负"
    }
}

// MARK: - 近期对局单行记录

private struct MatchHistoryRow: View {
    let record: MatchRecord

    private var badgeFill: Color {
        switch record.result {
        case .win:  return XiangqiTheme.jadeBadgeFill
        case .loss: return XiangqiTheme.lossBadgeFill
        case .draw: return XiangqiTheme.drawBadgeFill
        }
    }

    private var badgeTextColor: Color {
        switch record.result {
        case .win:  return XiangqiTheme.jadeGreen
        case .loss: return XiangqiTheme.vermilion
        case .draw: return XiangqiTheme.inkSecondary
        }
    }

    private var resultBadgeText: String {
        let sign = record.eloDelta >= 0 ? "+" : ""
        return "\(record.result.shortLabel) \(sign)\(record.eloDelta)"
    }

    private var formattedTime: String {
        let calendar = Calendar.current
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_Hans_CN")
        if calendar.isDateInToday(record.date) {
            formatter.dateFormat = "今天 HH:mm"
        } else if calendar.isDateInYesterday(record.date) {
            formatter.dateFormat = "昨天 HH:mm"
        } else {
            formatter.dateFormat = "M月d日"
        }
        return formatter.string(from: record.date)
    }

    var body: some View {
        HStack(spacing: 8) {
            HStack(spacing: 3) {
                Text("AI · \(record.difficulty.title)")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(XiangqiTheme.inkPrimary)
                Text("(执\(record.playerSide.shortName))")
                    .font(.system(size: 13.5, weight: .medium))
                    .foregroundStyle(record.playerSide == .red ? XiangqiTheme.vermilion : XiangqiTheme.inkPrimary)
            }
            .lineLimit(1)

            Spacer(minLength: 4)

            Text(resultBadgeText)
                .font(.system(size: 12, weight: .semibold, design: .rounded))
                .foregroundStyle(badgeTextColor)
                .padding(.horizontal, 9)
                .padding(.vertical, 3)
                .background(Capsule().fill(badgeFill))

            Text("\(record.totalRounds)回合 · \(formattedTime)")
                .font(.system(size: 12))
                .foregroundStyle(XiangqiTheme.inkSecondary)
                .lineLimit(1)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
    }
}
