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
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.GridOn
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.leongyutrading.lychinesechess.core.model.AIDifficulty
import com.leongyutrading.lychinesechess.core.model.PieceColor
import com.leongyutrading.lychinesechess.core.service.PlayerProfileState
import com.leongyutrading.lychinesechess.ui.theme.CircleBackButton
import com.leongyutrading.lychinesechess.ui.theme.MiniPieceToken
import com.leongyutrading.lychinesechess.ui.theme.RicePaperBackground
import com.leongyutrading.lychinesechess.ui.theme.XiangqiColors
import com.leongyutrading.lychinesechess.ui.theme.XiangqiRedSeal

@Composable
fun AISetupScreen(
    profile: PlayerProfileState,
    selectedDifficulty: AIDifficulty,
    selectedSide: PieceColor,
    onSelectDifficulty: (AIDifficulty) -> Unit,
    onSelectSide: (PieceColor) -> Unit,
    onBack: () -> Unit,
    onOpenStats: () -> Unit,
    onStartGame: () -> Unit
) {
    val recommended = AIDifficulty.recommended(profile.currentElo)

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
                    .padding(horizontal = 20.dp, vertical = 12.dp),
                verticalArrangement = Arrangement.spacedBy(16.dp)
            ) {
                Row(
                    verticalAlignment = Alignment.Top,
                    horizontalArrangement = Arrangement.spacedBy(12.dp)
                ) {
                    Box(modifier = Modifier.padding(top = 4.dp)) {
                        CircleBackButton(onClick = onBack)
                    }
                    Column(verticalArrangement = Arrangement.spacedBy(4.dp)) {
                        Row(
                            verticalAlignment = Alignment.CenterVertically,
                            horizontalArrangement = Arrangement.spacedBy(10.dp)
                        ) {
                            Text(
                                text = "中国象棋",
                                fontSize = 30.sp,
                                fontWeight = FontWeight.Bold,
                                fontFamily = FontFamily.Serif,
                                letterSpacing = 2.sp,
                                color = XiangqiColors.InkPrimary
                            )
                            XiangqiRedSeal()
                        }
                        Text(
                            text = "人机对战 · 水平测试",
                            fontSize = 13.5.sp,
                            fontWeight = FontWeight.Medium,
                            color = XiangqiColors.InkSecondary
                        )
                    }
                }

                CurrentRatingCard(profile = profile, onClick = onOpenStats)

                // 选择对弈难度
                Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
                    Text("选择对弈难度", fontSize = 15.sp, fontWeight = FontWeight.SemiBold, color = XiangqiColors.InkPrimary)
                    AIDifficulty.entries.forEach { diff ->
                        val isSelected = diff == selectedDifficulty
                        val lit = when (diff) {
                            AIDifficulty.EASY -> 1
                            AIDifficulty.MEDIUM -> 2
                            AIDifficulty.HARD -> 3
                            AIDifficulty.MASTER -> 4
                        }
                        Row(
                            verticalAlignment = Alignment.CenterVertically,
                            horizontalArrangement = Arrangement.spacedBy(10.dp),
                            modifier = Modifier
                                .fillMaxWidth()
                                .shadow(if (isSelected) 4.dp else 1.dp, RoundedCornerShape(14.dp))
                                .clip(RoundedCornerShape(14.dp))
                                .background(if (isSelected) XiangqiColors.CardSelectedFill else XiangqiColors.CardBg)
                                .border(
                                    width = if (isSelected) 1.8.dp else 1.dp,
                                    color = if (isSelected) XiangqiColors.CardSelectedBorder else XiangqiColors.CardBorder,
                                    shape = RoundedCornerShape(14.dp)
                                )
                                .clickable { onSelectDifficulty(diff) }
                                .padding(horizontal = 15.dp, vertical = 13.dp)
                        ) {
                            Column(
                                verticalArrangement = Arrangement.spacedBy(6.dp),
                                modifier = Modifier.weight(1f)
                            ) {
                                Row(
                                    verticalAlignment = Alignment.CenterVertically,
                                    horizontalArrangement = Arrangement.spacedBy(6.dp)
                                ) {
                                    Text(diff.title, fontSize = 17.sp, fontWeight = FontWeight.Bold, color = XiangqiColors.InkPrimary)
                                    Text(
                                        text = diff.subtitle,
                                        fontSize = 11.sp,
                                        color = XiangqiColors.InkSecondary,
                                        modifier = Modifier
                                            .clip(RoundedCornerShape(50))
                                            .background(XiangqiColors.ParchmentTint)
                                            .padding(horizontal = 7.dp, vertical = 2.dp)
                                    )
                                    if (diff == recommended) {
                                        Text(
                                            text = "推荐/当前水平",
                                            fontSize = 10.sp,
                                            fontWeight = FontWeight.SemiBold,
                                            color = Color.White,
                                            modifier = Modifier
                                                .clip(RoundedCornerShape(50))
                                                .background(XiangqiColors.CardSelectedBorder)
                                                .padding(horizontal = 7.dp, vertical = 2.dp)
                                        )
                                    }
                                }
                                Text(
                                    text = diff.cardDescription,
                                    fontSize = 12.5.sp,
                                    color = XiangqiColors.InkSecondary,
                                    maxLines = 1,
                                    overflow = TextOverflow.Ellipsis
                                )
                            }
                            Row(horizontalArrangement = Arrangement.spacedBy(3.dp)) {
                                MiniPieceToken("车", isRed = true, size = 20.dp, dimmed = lit < 1)
                                MiniPieceToken("马", isRed = true, size = 20.dp, dimmed = lit < 2)
                                MiniPieceToken("炮", isRed = true, size = 20.dp, dimmed = lit < 3)
                                MiniPieceToken("帅", isRed = true, size = 20.dp, dimmed = lit < 4)
                            }
                        }
                    }
                }

                // 选择执子先手
                Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
                    Text("选择执子先手", fontSize = 15.sp, fontWeight = FontWeight.SemiBold, color = XiangqiColors.InkPrimary)
                    Row(horizontalArrangement = Arrangement.spacedBy(12.dp), modifier = Modifier.fillMaxWidth()) {
                        SideCard(
                            title = "执红先手",
                            subtitle = "红棋先行，掌握主动",
                            pieceChar = "帅",
                            isRed = true,
                            isSelected = selectedSide == PieceColor.RED,
                            onClick = { onSelectSide(PieceColor.RED) },
                            modifier = Modifier.weight(1f)
                        )
                        SideCard(
                            title = "执黑后手",
                            subtitle = "黑棋后发，见招拆招",
                            pieceChar = "将",
                            isRed = false,
                            isSelected = selectedSide == PieceColor.BLACK,
                            onClick = { onSelectSide(PieceColor.BLACK) },
                            modifier = Modifier.weight(1f)
                        )
                    }
                }

                // 开始对弈
                Column(
                    horizontalAlignment = Alignment.CenterHorizontally,
                    verticalArrangement = Arrangement.spacedBy(9.dp),
                    modifier = Modifier.padding(top = 4.dp)
                ) {
                    Button(
                        onClick = onStartGame,
                        shape = RoundedCornerShape(14.dp),
                        colors = ButtonDefaults.buttonColors(containerColor = XiangqiColors.Vermilion, contentColor = Color.White),
                        modifier = Modifier
                            .fillMaxWidth()
                            .height(52.dp)
                    ) {
                        Icon(Icons.Filled.GridOn, contentDescription = null, modifier = Modifier.size(18.dp))
                        Spacer(Modifier.width(8.dp))
                        Text("开始对弈", fontSize = 18.sp, fontWeight = FontWeight.Bold, letterSpacing = 2.sp)
                    }
                    Text(
                        text = "对局结果将计入 Elo 评分，评估真实棋力",
                        fontSize = 12.5.sp,
                        color = XiangqiColors.InkSecondary,
                        textAlign = TextAlign.Center
                    )
                }
            }
        }
    }
}

@Composable
private fun SideCard(
    title: String,
    subtitle: String,
    pieceChar: String,
    isRed: Boolean,
    isSelected: Boolean,
    onClick: () -> Unit,
    modifier: Modifier = Modifier
) {
    Row(
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(10.dp),
        modifier = modifier
            .shadow(if (isSelected) 3.dp else 1.dp, RoundedCornerShape(14.dp))
            .clip(RoundedCornerShape(14.dp))
            .background(if (isSelected) XiangqiColors.CardSelectedFill else XiangqiColors.CardBg)
            .border(
                width = if (isSelected) 1.8.dp else 1.dp,
                color = if (isSelected) XiangqiColors.CardSelectedBorder else XiangqiColors.CardBorder,
                shape = RoundedCornerShape(14.dp)
            )
            .clickable(onClick = onClick)
            .padding(horizontal = 12.dp, vertical = 12.dp)
    ) {
        Box(
            contentAlignment = Alignment.Center,
            modifier = Modifier
                .size(34.dp)
                .clip(CircleShape)
                .background(if (isRed) XiangqiColors.Vermilion else XiangqiColors.BlackPieceText)
                .border(1.dp, Color.White.copy(alpha = 0.4f), CircleShape)
        ) {
            Text(pieceChar, fontSize = 17.sp, fontWeight = FontWeight.Bold, fontFamily = FontFamily.Serif, color = Color.White)
        }
        Column(verticalArrangement = Arrangement.spacedBy(2.dp)) {
            Text(
                text = title,
                fontSize = 15.sp,
                fontWeight = FontWeight.Bold,
                color = if (isRed) XiangqiColors.Vermilion else XiangqiColors.InkPrimary
            )
            Text(
                text = subtitle,
                fontSize = 11.sp,
                color = XiangqiColors.InkSecondary,
                maxLines = 1,
                overflow = TextOverflow.Ellipsis
            )
        }
    }
}
