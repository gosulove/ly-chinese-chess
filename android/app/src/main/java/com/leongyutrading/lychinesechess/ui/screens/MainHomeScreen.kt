package com.leongyutrading.lychinesechess.ui.screens

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.KeyboardArrowRight
import androidx.compose.material.icons.filled.Memory
import androidx.compose.material.icons.filled.MilitaryTech
import androidx.compose.material.icons.filled.Wifi
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.leongyutrading.lychinesechess.core.service.PlayerProfileState
import com.leongyutrading.lychinesechess.ui.theme.ChineseFramedCard
import com.leongyutrading.lychinesechess.ui.theme.MiniPieceToken
import com.leongyutrading.lychinesechess.ui.theme.RicePaperBackground
import com.leongyutrading.lychinesechess.ui.theme.SignatureFooter
import com.leongyutrading.lychinesechess.ui.theme.XiangqiColors
import com.leongyutrading.lychinesechess.ui.theme.XiangqiRedSeal

@Composable
fun MainHomeScreen(
    profile: PlayerProfileState,
    onOpenStats: () -> Unit,
    onOpenAISetup: () -> Unit,
    onOpenOnlineLobby: () -> Unit
) {
    RicePaperBackground(showBambooAccents = true) {
        Column(
            modifier = Modifier
                .fillMaxSize()
                .statusBarsPadding()
                .navigationBarsPadding(),
            horizontalAlignment = Alignment.CenterHorizontally
        ) {
            Column(
                modifier = Modifier
                    .weight(1f)
                    .widthIn(max = 560.dp)
                    .fillMaxWidth()
                    .verticalScroll(rememberScrollState())
                    .padding(horizontal = 20.dp, vertical = 16.dp),
                verticalArrangement = Arrangement.spacedBy(20.dp)
            ) {
                // 标题
                Column(verticalArrangement = Arrangement.spacedBy(6.dp)) {
                    Row(
                        verticalAlignment = Alignment.CenterVertically,
                        horizontalArrangement = Arrangement.spacedBy(10.dp)
                    ) {
                        Text(
                            text = "中国象棋",
                            fontSize = 34.sp,
                            fontWeight = FontWeight.Bold,
                            fontFamily = FontFamily.Serif,
                            letterSpacing = 2.sp,
                            color = XiangqiColors.InkPrimary
                        )
                        XiangqiRedSeal()
                    }
                    Text(
                        text = "对弈 · 水平测试",
                        fontSize = 14.sp,
                        fontWeight = FontWeight.Medium,
                        color = XiangqiColors.InkSecondary
                    )
                }

                // 当前水平卡片
                CurrentRatingCard(profile = profile, onClick = onOpenStats)

                // 大卡片 1：人机对战（金棕色边框）
                ChineseFramedCard(
                    fillColor = XiangqiColors.CardBg,
                    borderColor = XiangqiColors.CardSelectedBorder,
                    cornerRadius = 18.dp,
                    onClick = onOpenAISetup,
                    modifier = Modifier.fillMaxWidth()
                ) {
                    Row(
                        verticalAlignment = Alignment.CenterVertically,
                        horizontalArrangement = Arrangement.spacedBy(14.dp),
                        modifier = Modifier
                            .fillMaxWidth()
                            .padding(horizontal = 18.dp, vertical = 22.dp)
                    ) {
                        Box(
                            contentAlignment = Alignment.Center,
                            modifier = Modifier
                                .size(66.dp)
                                .clip(RoundedCornerShape(14.dp))
                                .background(
                                    Brush.linearGradient(
                                        listOf(XiangqiColors.BambooBoardTop, XiangqiColors.BambooBoardBottom)
                                    )
                                )
                                .border(1.2.dp, XiangqiColors.BoardOuterGroove.copy(alpha = 0.6f), RoundedCornerShape(14.dp))
                        ) {
                            Box(modifier = Modifier.offset(x = (-9).dp, y = 8.dp)) {
                                MiniPieceToken(character = "帅", isRed = true, size = 34.dp)
                            }
                            Box(
                                contentAlignment = Alignment.Center,
                                modifier = Modifier
                                    .offset(x = 13.dp, y = (-11).dp)
                                    .size(28.dp)
                                    .clip(CircleShape)
                                    .background(XiangqiColors.PieceWoodLight)
                                    .border(1.dp, XiangqiColors.PieceRim, CircleShape)
                            ) {
                                Icon(
                                    imageVector = Icons.Filled.Memory,
                                    contentDescription = null,
                                    tint = XiangqiColors.BoardLine,
                                    modifier = Modifier.size(16.dp)
                                )
                            }
                        }

                        Column(
                            verticalArrangement = Arrangement.spacedBy(6.dp),
                            modifier = Modifier.weight(1f)
                        ) {
                            Text(
                                text = "人机对战",
                                fontSize = 22.sp,
                                fontWeight = FontWeight.Bold,
                                fontFamily = FontFamily.Serif,
                                color = XiangqiColors.InkPrimary
                            )
                            Text(
                                text = "初级 · 中级 · 高级三档 AI，计入 Elo 水平评估",
                                fontSize = 13.sp,
                                lineHeight = 18.sp,
                                color = XiangqiColors.InkSecondary
                            )
                            Text(
                                text = "单人挑战 · 离线可玩",
                                fontSize = 11.5.sp,
                                fontWeight = FontWeight.Medium,
                                color = XiangqiColors.BoardLine,
                                modifier = Modifier
                                    .clip(RoundedCornerShape(50))
                                    .background(XiangqiColors.ParchmentTint)
                                    .padding(horizontal = 10.dp, vertical = 4.dp)
                            )
                        }

                        Box(
                            contentAlignment = Alignment.Center,
                            modifier = Modifier
                                .size(32.dp)
                                .clip(CircleShape)
                                .background(XiangqiColors.ParchmentTint)
                        ) {
                            Icon(
                                imageVector = Icons.AutoMirrored.Filled.KeyboardArrowRight,
                                contentDescription = null,
                                tint = XiangqiColors.CardSelectedBorder,
                                modifier = Modifier.size(20.dp)
                            )
                        }
                    }
                }

                // 大卡片 2：好友切磋（朱红色边框）
                ChineseFramedCard(
                    fillColor = XiangqiColors.CardBlushFill,
                    borderColor = XiangqiColors.Vermilion.copy(alpha = 0.85f),
                    cornerRadius = 18.dp,
                    onClick = onOpenOnlineLobby,
                    modifier = Modifier.fillMaxWidth()
                ) {
                    Row(
                        verticalAlignment = Alignment.CenterVertically,
                        horizontalArrangement = Arrangement.spacedBy(14.dp),
                        modifier = Modifier
                            .fillMaxWidth()
                            .padding(horizontal = 18.dp, vertical = 22.dp)
                    ) {
                        Box(
                            contentAlignment = Alignment.Center,
                            modifier = Modifier
                                .size(66.dp)
                                .clip(CircleShape)
                                .background(XiangqiColors.Vermilion.copy(alpha = 0.08f))
                        ) {
                            Icon(
                                imageVector = Icons.Filled.Wifi,
                                contentDescription = null,
                                tint = XiangqiColors.Vermilion,
                                modifier = Modifier
                                    .offset(y = (-20).dp)
                                    .size(16.dp)
                            )
                            Row(
                                horizontalArrangement = Arrangement.spacedBy((-6).dp),
                                modifier = Modifier.offset(y = 5.dp)
                            ) {
                                MiniPieceToken(character = "帅", isRed = true, size = 32.dp)
                                MiniPieceToken(character = "将", isRed = false, size = 32.dp)
                            }
                        }

                        Column(
                            verticalArrangement = Arrangement.spacedBy(6.dp),
                            modifier = Modifier.weight(1f)
                        ) {
                            Text(
                                text = "好友切磋",
                                fontSize = 22.sp,
                                fontWeight = FontWeight.Bold,
                                fontFamily = FontFamily.Serif,
                                color = XiangqiColors.InkPrimary
                            )
                            Text(
                                text = "创建房间或输入房号，跨平台实时联机对弈",
                                fontSize = 13.sp,
                                lineHeight = 18.sp,
                                color = XiangqiColors.InkSecondary
                            )
                            Text(
                                text = "远程联机 · 跨平台对战",
                                fontSize = 11.5.sp,
                                fontWeight = FontWeight.Medium,
                                color = XiangqiColors.Vermilion,
                                modifier = Modifier
                                    .clip(RoundedCornerShape(50))
                                    .background(XiangqiColors.LossBadgeFill)
                                    .padding(horizontal = 10.dp, vertical = 4.dp)
                            )
                        }

                        Box(
                            contentAlignment = Alignment.Center,
                            modifier = Modifier
                                .size(32.dp)
                                .clip(CircleShape)
                                .background(XiangqiColors.LossBadgeFill)
                        ) {
                            Icon(
                                imageVector = Icons.AutoMirrored.Filled.KeyboardArrowRight,
                                contentDescription = null,
                                tint = XiangqiColors.Vermilion,
                                modifier = Modifier.size(20.dp)
                            )
                        }
                    }
                }
            }

            SignatureFooter()
        }
    }
}

@Composable
fun CurrentRatingCard(
    profile: PlayerProfileState,
    onClick: () -> Unit
) {
    val summaryLine = if (profile.totalGames == 0) {
        "尚未对局 · 点击查看段位与战绩详情"
    } else {
        val base = "胜率 ${profile.overallWinRateText} · 总对局 ${profile.totalGames}场 · 胜 ${profile.totalWins} 负 ${profile.totalLosses}"
        if (profile.totalDraws > 0) "$base 和 ${profile.totalDraws}" else base
    }

    Box(
        modifier = Modifier
            .fillMaxWidth()
            .shadow(3.dp, RoundedCornerShape(14.dp))
            .clip(RoundedCornerShape(14.dp))
            .background(XiangqiColors.ParchmentTint)
            .border(1.dp, XiangqiColors.CardBorder, RoundedCornerShape(14.dp))
            .clickable(onClick = onClick)
    ) {
        Box(
            modifier = Modifier
                .matchParentSize()
                .padding(4.dp)
                .border(0.9.dp, XiangqiColors.CardSelectedBorder.copy(alpha = 0.45f), RoundedCornerShape(11.dp))
        )
        Row(
            verticalAlignment = Alignment.CenterVertically,
            modifier = Modifier
                .fillMaxWidth()
                .padding(horizontal = 16.dp, vertical = 14.dp)
        ) {
            Column(
                verticalArrangement = Arrangement.spacedBy(6.dp),
                modifier = Modifier.weight(1f)
            ) {
                Text(
                    text = "当前水平：${profile.rankTier.title} · Elo ${profile.currentElo}",
                    fontSize = 16.5.sp,
                    fontWeight = FontWeight.Bold,
                    color = XiangqiColors.InkPrimary
                )
                Row(
                    verticalAlignment = Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.spacedBy(5.dp)
                ) {
                    Icon(
                        imageVector = Icons.Filled.MilitaryTech,
                        contentDescription = null,
                        tint = XiangqiColors.GoldAccent,
                        modifier = Modifier.size(16.dp)
                    )
                    Text(
                        text = summaryLine,
                        fontSize = 13.sp,
                        color = XiangqiColors.InkSecondary,
                        maxLines = 1,
                        overflow = TextOverflow.Ellipsis
                    )
                }
            }
            Icon(
                imageVector = Icons.AutoMirrored.Filled.KeyboardArrowRight,
                contentDescription = null,
                tint = XiangqiColors.CardSelectedBorder,
                modifier = Modifier.size(20.dp)
            )
        }
    }
}
