package com.leongyutrading.lychinesechess.ui.screens

import android.graphics.Paint
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.PathEffect
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.drawscope.drawIntoCanvas
import androidx.compose.ui.graphics.nativeCanvas
import androidx.compose.ui.graphics.toArgb
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.leongyutrading.lychinesechess.core.model.AIDifficulty
import com.leongyutrading.lychinesechess.core.model.MatchRecord
import com.leongyutrading.lychinesechess.core.model.PieceColor
import com.leongyutrading.lychinesechess.core.model.PlayerMatchResult
import com.leongyutrading.lychinesechess.core.model.RankTier
import com.leongyutrading.lychinesechess.core.service.EloTrendPoint
import com.leongyutrading.lychinesechess.core.service.PlayerProfileState
import com.leongyutrading.lychinesechess.ui.theme.ChineseFramedCard
import com.leongyutrading.lychinesechess.ui.theme.CircleBackButton
import com.leongyutrading.lychinesechess.ui.theme.RicePaperBackground
import com.leongyutrading.lychinesechess.ui.theme.XiangqiColors
import java.text.SimpleDateFormat
import java.util.Calendar
import java.util.Date
import java.util.Locale

@Composable
fun StatsScreen(
    profile: PlayerProfileState,
    onBack: () -> Unit
) {
    val tier = profile.rankTier
    val progress = tier.progress(profile.currentElo)
    val percentile = RankTier.estimatedPercentile(profile.currentElo)
    val trendPoints = remember(profile.history, profile.currentElo) { profile.recentEloTrend(15) }

    RicePaperBackground(showBambooAccents = true) {
        Column(
            modifier = Modifier
                .fillMaxSize()
                .statusBarsPadding()
                .navigationBarsPadding(),
            horizontalAlignment = Alignment.CenterHorizontally
        ) {
            // 顶部导航栏
            Row(
                verticalAlignment = Alignment.CenterVertically,
                modifier = Modifier
                    .widthIn(max = 580.dp)
                    .fillMaxWidth()
                    .padding(horizontal = 16.dp, vertical = 8.dp)
            ) {
                CircleBackButton(onClick = onBack)
                Spacer(Modifier.weight(1f))
                Text(
                    text = "水平评估与战绩",
                    fontSize = 19.sp,
                    fontWeight = FontWeight.Bold,
                    fontFamily = FontFamily.Serif,
                    color = XiangqiColors.InkPrimary
                )
                Spacer(Modifier.weight(1f))
                Spacer(Modifier.size(36.dp))
            }

            Column(
                modifier = Modifier
                    .weight(1f)
                    .widthIn(max = 580.dp)
                    .fillMaxWidth()
                    .verticalScroll(rememberScrollState())
                    .padding(horizontal = 18.dp, vertical = 6.dp),
                verticalArrangement = Arrangement.spacedBy(16.dp)
            ) {
                // 顶部环形 Elo 仪表盘卡片
                ChineseFramedCard(
                    fillColor = XiangqiColors.CardBg,
                    borderColor = XiangqiColors.CardSelectedBorder,
                    cornerRadius = 18.dp,
                    modifier = Modifier.fillMaxWidth()
                ) {
                    Column(
                        horizontalAlignment = Alignment.CenterHorizontally,
                        verticalArrangement = Arrangement.spacedBy(14.dp),
                        modifier = Modifier
                            .fillMaxWidth()
                            .padding(horizontal = 18.dp, vertical = 20.dp)
                    ) {
                        Box(
                            contentAlignment = Alignment.Center,
                            modifier = Modifier.size(176.dp)
                        ) {
                            Canvas(modifier = Modifier.fillMaxSize()) {
                                val strokePx = 11.dp.toPx()
                                val inset = strokePx / 2f + 4.dp.toPx()
                                val arcSize = Size(size.width - inset * 2, size.height - inset * 2)
                                val topLeft = Offset(inset, inset)
                                drawArc(
                                    color = XiangqiColors.ParchmentTint,
                                    startAngle = 140f,
                                    sweepAngle = 260f,
                                    useCenter = false,
                                    topLeft = topLeft,
                                    size = arcSize,
                                    style = Stroke(width = strokePx, cap = StrokeCap.Round)
                                )
                                drawArc(
                                    brush = Brush.sweepGradient(
                                        listOf(XiangqiColors.GoldAccent, XiangqiColors.Vermilion, XiangqiColors.GoldHighlight)
                                    ),
                                    startAngle = 140f,
                                    sweepAngle = 260f * progress.coerceAtLeast(0.06f),
                                    useCenter = false,
                                    topLeft = topLeft,
                                    size = arcSize,
                                    style = Stroke(width = strokePx, cap = StrokeCap.Round)
                                )
                            }

                            Column(horizontalAlignment = Alignment.CenterHorizontally) {
                                Text("当前 Elo 评分", fontSize = 12.5.sp, color = XiangqiColors.InkSecondary)
                                Text(
                                    text = "${profile.currentElo}",
                                    fontSize = 38.sp,
                                    fontWeight = FontWeight.Bold,
                                    color = XiangqiColors.Vermilion
                                )
                                Text(
                                    text = tier.title,
                                    fontSize = 13.sp,
                                    fontWeight = FontWeight.SemiBold,
                                    color = Color.White,
                                    modifier = Modifier
                                        .clip(RoundedCornerShape(50))
                                        .background(
                                            Brush.horizontalGradient(listOf(XiangqiColors.Vermilion, XiangqiColors.GoldAccent))
                                        )
                                        .padding(horizontal = 14.dp, vertical = 4.dp)
                                )
                            }
                        }

                        val nextText = if (tier.nextTierTitle != null && tier.nextTierElo != null) {
                            "超越了 %.1f%% 的棋友 · 离${tier.nextTierTitle}还差 ${(tier.nextTierElo - profile.currentElo).coerceAtLeast(0)} 分".format(percentile)
                        } else {
                            "超越了 %.1f%% 的棋友 · 已荣登最高段位「棋坛名家」".format(percentile)
                        }
                        Text(nextText, fontSize = 12.5.sp, color = XiangqiColors.InkSecondary, textAlign = TextAlign.Center)

                        HorizontalDivider(color = XiangqiColors.CardBorder.copy(alpha = 0.8f))

                        Row(
                            modifier = Modifier.fillMaxWidth(),
                            horizontalArrangement = Arrangement.SpaceEvenly
                        ) {
                            Column(horizontalAlignment = Alignment.CenterHorizontally) {
                                Text("总对局", fontSize = 12.sp, color = XiangqiColors.InkSecondary)
                                Text("${profile.totalGames}", fontSize = 19.sp, fontWeight = FontWeight.Bold, color = XiangqiColors.InkPrimary)
                            }
                            Column(horizontalAlignment = Alignment.CenterHorizontally) {
                                Text("胜率", fontSize = 12.sp, color = XiangqiColors.InkSecondary)
                                Text(profile.overallWinRateText, fontSize = 19.sp, fontWeight = FontWeight.Bold, color = XiangqiColors.InkPrimary)
                            }
                            Column(horizontalAlignment = Alignment.CenterHorizontally) {
                                Text("战绩", fontSize = 12.sp, color = XiangqiColors.InkSecondary)
                                Text("${profile.totalWins}胜 · ${profile.totalLosses}负", fontSize = 16.sp, fontWeight = FontWeight.Bold, color = XiangqiColors.InkPrimary)
                            }
                        }
                    }
                }

                // 四档难度胜率统计（2×2 网格）
                Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
                    Text("难度胜率统计", fontSize = 15.5.sp, fontWeight = FontWeight.SemiBold, color = XiangqiColors.InkPrimary)
                    AIDifficulty.entries.chunked(2).forEach { rowItems ->
                        Row(horizontalArrangement = Arrangement.spacedBy(10.dp), modifier = Modifier.fillMaxWidth()) {
                            rowItems.forEach { diff ->
                                val st = profile.statsFor(diff)
                                val tagFill = when (diff) {
                                    AIDifficulty.EASY -> XiangqiColors.ParchmentTint
                                    AIDifficulty.MEDIUM -> XiangqiColors.CardSelectedFill
                                    AIDifficulty.HARD -> XiangqiColors.LossBadgeFill
                                    AIDifficulty.MASTER -> Color(0xFFF3E2D4)
                                }
                                val tagColor = when (diff) {
                                    AIDifficulty.EASY -> XiangqiColors.BoardLine
                                    AIDifficulty.MEDIUM -> XiangqiColors.GoldAccent
                                    AIDifficulty.HARD -> XiangqiColors.Vermilion
                                    AIDifficulty.MASTER -> Color(0xFF6B1E1A)
                                }
                                Column(
                                    horizontalAlignment = Alignment.CenterHorizontally,
                                    verticalArrangement = Arrangement.spacedBy(6.dp),
                                    modifier = Modifier
                                        .weight(1f)
                                        .clip(RoundedCornerShape(14.dp))
                                        .background(XiangqiColors.CardBg)
                                        .border(1.dp, XiangqiColors.CardBorder, RoundedCornerShape(14.dp))
                                        .padding(vertical = 12.dp, horizontal = 8.dp)
                                ) {
                                    Text(
                                        text = diff.title,
                                        fontSize = 12.sp,
                                        fontWeight = FontWeight.SemiBold,
                                        color = tagColor,
                                        modifier = Modifier
                                            .clip(RoundedCornerShape(50))
                                            .background(tagFill)
                                            .padding(horizontal = 10.dp, vertical = 3.dp)
                                    )
                                    Text("胜率 ${st.winRateText}", fontSize = 14.5.sp, fontWeight = FontWeight.Bold, color = XiangqiColors.InkPrimary)
                                    Text("胜 ${st.wins} 负 ${st.losses}", fontSize = 11.5.sp, color = XiangqiColors.InkSecondary)
                                }
                            }
                        }
                    }
                }

                // 近期 Elo 走势图（原生 Compose Canvas 绘制平滑折线与渐变填充）
                ChineseFramedCard(
                    fillColor = XiangqiColors.CardBg,
                    borderColor = XiangqiColors.CardBorder,
                    cornerRadius = 16.dp,
                    modifier = Modifier.fillMaxWidth()
                ) {
                    Column(
                        verticalArrangement = Arrangement.spacedBy(10.dp),
                        modifier = Modifier.padding(16.dp)
                    ) {
                        Text("近期 Elo 走势", fontSize = 15.5.sp, fontWeight = FontWeight.SemiBold, color = XiangqiColors.InkPrimary)
                        EloTrendChartCanvas(points = trendPoints, modifier = Modifier.fillMaxWidth().height(165.dp))
                        if (profile.totalGames == 0) {
                            Text("完成首场人机对局后，此处将自动绘制您的 Elo 棋力成长曲线。", fontSize = 12.sp, color = XiangqiColors.InkTertiary)
                        }
                    }
                }

                // 近期对局记录
                Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
                    Text("近期对局", fontSize = 15.5.sp, fontWeight = FontWeight.SemiBold, color = XiangqiColors.InkPrimary)
                    if (profile.history.isEmpty()) {
                        Box(
                            contentAlignment = Alignment.Center,
                            modifier = Modifier
                                .fillMaxWidth()
                                .clip(RoundedCornerShape(16.dp))
                                .background(XiangqiColors.CardBg)
                                .border(1.dp, XiangqiColors.CardBorder, RoundedCornerShape(16.dp))
                                .padding(vertical = 26.dp, horizontal = 16.dp)
                        ) {
                            Text("暂无历史对局记录，快去开启一场人机对弈吧", fontSize = 13.5.sp, color = XiangqiColors.InkSecondary)
                        }
                    } else {
                        Column(
                            modifier = Modifier
                                .fillMaxWidth()
                                .clip(RoundedCornerShape(16.dp))
                                .background(XiangqiColors.CardBg)
                                .border(1.dp, XiangqiColors.CardBorder, RoundedCornerShape(16.dp))
                        ) {
                            val recent = profile.history.take(20)
                            recent.forEachIndexed { idx, rec ->
                                MatchHistoryItemRow(rec)
                                if (idx < recent.lastIndex) {
                                    HorizontalDivider(
                                        color = XiangqiColors.CardBorder.copy(alpha = 0.65f),
                                        modifier = Modifier.padding(horizontal = 14.dp)
                                    )
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}

@Composable
private fun EloTrendChartCanvas(points: List<EloTrendPoint>, modifier: Modifier = Modifier) {
    val labelPaint = remember {
        Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = XiangqiColors.InkTertiary.toArgb()
            textSize = 28f
            textAlign = Paint.Align.RIGHT
        }
    }
    val latestPaint = remember {
        Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = XiangqiColors.Vermilion.toArgb()
            textSize = 32f
            isFakeBoldText = true
            textAlign = Paint.Align.CENTER
        }
    }

    Canvas(modifier = modifier) {
        val leftPad = 42.dp.toPx()
        val rightPad = 18.dp.toPx()
        val topPad = 24.dp.toPx()
        val bottomPad = 16.dp.toPx()
        val chartW = (size.width - leftPad - rightPad).coerceAtLeast(10f)
        val chartH = (size.height - topPad - bottomPad).coerceAtLeast(10f)

        val elos = points.map { it.elo }
        val minVal = ((elos.minOrNull() ?: 1200) - 40) / 50 * 50
        val maxVal = maxOf(minVal + 100, ((elos.maxOrNull() ?: 1200) + 60) / 50 * 50)
        val span = (maxVal - minVal).coerceAtLeast(1).toFloat()

        // 水平虚线网格
        val gridSteps = 3
        for (i in 0..gridSteps) {
            val frac = i.toFloat() / gridSteps
            val y = topPad + chartH * (1f - frac)
            drawLine(
                color = XiangqiColors.CardBorder,
                start = Offset(leftPad, y),
                end = Offset(size.width - rightPad, y),
                strokeWidth = 1.dp.toPx(),
                pathEffect = PathEffect.dashPathEffect(floatArrayOf(8f, 8f), 0f)
            )
            val tickVal = (minVal + (span * frac)).toInt()
            drawIntoCanvas { canvas ->
                canvas.nativeCanvas.drawText("$tickVal", leftPad - 8.dp.toPx(), y + 9f, labelPaint)
            }
        }

        if (points.isEmpty()) return@Canvas

        val coords = points.mapIndexed { idx, pt ->
            val x = if (points.size == 1) leftPad + chartW * 0.5f else leftPad + (idx.toFloat() / (points.size - 1)) * chartW
            val y = topPad + chartH * (1f - ((pt.elo - minVal).toFloat() / span))
            Offset(x, y)
        }

        if (coords.size >= 2) {
            val linePath = Path().apply {
                moveTo(coords[0].x, coords[0].y)
                for (i in 1 until coords.size) {
                    val prev = coords[i - 1]
                    val cur = coords[i]
                    val midX = (prev.x + cur.x) * 0.5f
                    cubicTo(midX, prev.y, midX, cur.y, cur.x, cur.y)
                }
            }
            val fillPath = Path().apply {
                addPath(linePath)
                lineTo(coords.last().x, topPad + chartH)
                lineTo(coords.first().x, topPad + chartH)
                close()
            }
            drawPath(
                path = fillPath,
                brush = Brush.verticalGradient(
                    colors = listOf(XiangqiColors.Vermilion.copy(alpha = 0.22f), Color.Transparent),
                    startY = topPad,
                    endY = topPad + chartH
                )
            )
            drawPath(
                path = linePath,
                color = XiangqiColors.Vermilion,
                style = Stroke(width = 2.6.dp.toPx(), cap = StrokeCap.Round)
            )
        }

        val lastPt = coords.last()
        drawCircle(color = Color.White, radius = 6.dp.toPx(), center = lastPt)
        drawCircle(color = XiangqiColors.Vermilion, radius = 4.2.dp.toPx(), center = lastPt)
        drawIntoCanvas { canvas ->
            canvas.nativeCanvas.drawText("${points.last().elo}", lastPt.x, lastPt.y - 12.dp.toPx(), latestPaint)
        }
    }
}

@Composable
private fun MatchHistoryItemRow(record: MatchRecord) {
    val (badgeFill, badgeText) = when (record.result) {
        PlayerMatchResult.WIN -> XiangqiColors.JadeBadgeFill to XiangqiColors.JadeGreen
        PlayerMatchResult.LOSS -> XiangqiColors.LossBadgeFill to XiangqiColors.Vermilion
        PlayerMatchResult.DRAW -> XiangqiColors.DrawBadgeFill to XiangqiColors.InkSecondary
    }
    val sign = if (record.eloDelta >= 0) "+" else ""
    val timeLabel = remember(record.timestampMs) { formatMatchTime(record.timestampMs) }

    Row(
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(8.dp),
        modifier = Modifier
            .fillMaxWidth()
            .padding(horizontal = 14.dp, vertical = 12.dp)
    ) {
        Row {
            Text("AI · ${record.difficulty.title} ", fontSize = 14.sp, fontWeight = FontWeight.SemiBold, color = XiangqiColors.InkPrimary)
            Text(
                text = "(执${record.playerSide.shortName})",
                fontSize = 13.5.sp,
                fontWeight = FontWeight.Medium,
                color = if (record.playerSide == PieceColor.RED) XiangqiColors.Vermilion else XiangqiColors.InkPrimary
            )
        }
        Spacer(Modifier.weight(1f))
        Text(
            text = "${record.result.shortLabel} $sign${record.eloDelta}",
            fontSize = 12.sp,
            fontWeight = FontWeight.SemiBold,
            color = badgeText,
            modifier = Modifier
                .clip(RoundedCornerShape(50))
                .background(badgeFill)
                .padding(horizontal = 9.dp, vertical = 3.dp)
        )
        Text("${record.totalRounds}回合 · $timeLabel", fontSize = 11.5.sp, color = XiangqiColors.InkSecondary)
    }
}

private fun formatMatchTime(ts: Long): String {
    val cal = Calendar.getInstance()
    val target = Calendar.getInstance().apply { timeInMillis = ts }
    val sameYear = cal.get(Calendar.YEAR) == target.get(Calendar.YEAR)
    val dayDiff = cal.get(Calendar.DAY_OF_YEAR) - target.get(Calendar.DAY_OF_YEAR)
    val fmt = when {
        sameYear && dayDiff == 0 -> SimpleDateFormat("今天 HH:mm", Locale.CHINA)
        sameYear && dayDiff == 1 -> SimpleDateFormat("昨天 HH:mm", Locale.CHINA)
        else -> SimpleDateFormat("M月d日", Locale.CHINA)
    }
    return fmt.format(Date(ts))
}
