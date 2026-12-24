package com.leongyutrading.lychinesechess.ui.screens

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
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.BasicTextField
import androidx.compose.foundation.text.KeyboardActions
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.ArrowForward
import androidx.compose.material.icons.filled.Brush
import androidx.compose.material.icons.filled.Lightbulb
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.ImeAction
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.leongyutrading.lychinesechess.ui.theme.ChineseFramedCard
import com.leongyutrading.lychinesechess.ui.theme.MiniPieceToken
import com.leongyutrading.lychinesechess.ui.theme.RicePaperBackground
import com.leongyutrading.lychinesechess.ui.theme.SignatureFooter
import com.leongyutrading.lychinesechess.ui.theme.XiangqiColors
import com.leongyutrading.lychinesechess.ui.theme.XiangqiRedSeal

@Composable
fun NicknameSetupScreen(
    onSaveNickname: (String) -> Unit
) {
    var input by remember { mutableStateOf("") }
    val trimmed = input.trim()
    val isValid = trimmed.isNotEmpty() && trimmed.length <= 8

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
                    .widthIn(max = 520.dp)
                    .fillMaxWidth()
                    .verticalScroll(rememberScrollState())
                    .padding(horizontal = 22.dp, vertical = 18.dp),
                verticalArrangement = Arrangement.spacedBy(24.dp)
            ) {
                // 顶部标题与朱红印章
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

                // 居中设置卡片
                ChineseFramedCard(
                    fillColor = XiangqiColors.CardBg,
                    borderColor = XiangqiColors.CardSelectedBorder,
                    cornerRadius = 18.dp,
                    modifier = Modifier.fillMaxWidth()
                ) {
                    Column(
                        horizontalAlignment = Alignment.CenterHorizontally,
                        verticalArrangement = Arrangement.spacedBy(18.dp),
                        modifier = Modifier
                            .fillMaxWidth()
                            .padding(horizontal = 22.dp, vertical = 28.dp)
                    ) {
                        // 木质徽章
                        Box(
                            contentAlignment = Alignment.Center,
                            modifier = Modifier
                                .size(92.dp)
                                .shadow(6.dp, CircleShape)
                                .clip(CircleShape)
                                .background(
                                    Brush.radialGradient(
                                        colors = listOf(XiangqiColors.PieceWoodLight, XiangqiColors.PieceWoodDark)
                                    )
                                )
                                .border(2.dp, XiangqiColors.PieceRim, CircleShape)
                        ) {
                            Column(
                                horizontalAlignment = Alignment.CenterHorizontally,
                                verticalArrangement = Arrangement.spacedBy(2.dp)
                            ) {
                                Icon(
                                    imageVector = Icons.Filled.Brush,
                                    contentDescription = null,
                                    tint = XiangqiColors.BoardLine,
                                    modifier = Modifier.size(20.dp)
                                )
                                MiniPieceToken(character = "帅", isRed = true, size = 36.dp)
                            }
                        }

                        Column(
                            horizontalAlignment = Alignment.CenterHorizontally,
                            verticalArrangement = Arrangement.spacedBy(8.dp)
                        ) {
                            Text(
                                text = "欢迎来到中国象棋",
                                fontSize = 24.sp,
                                fontWeight = FontWeight.Bold,
                                fontFamily = FontFamily.Serif,
                                color = XiangqiColors.InkPrimary
                            )
                            Text(
                                text = "首次开启请设置您的对局昵称，\n设置后将永久保存",
                                fontSize = 14.sp,
                                lineHeight = 20.sp,
                                textAlign = TextAlign.Center,
                                color = XiangqiColors.InkSecondary
                            )
                        }

                        Column(
                            verticalArrangement = Arrangement.spacedBy(8.dp),
                            modifier = Modifier.fillMaxWidth()
                        ) {
                            Row(
                                verticalAlignment = Alignment.CenterVertically,
                                modifier = Modifier
                                    .fillMaxWidth()
                                    .clip(RoundedCornerShape(12.dp))
                                    .background(XiangqiColors.CardBg)
                                    .border(1.5.dp, XiangqiColors.CardSelectedBorder, RoundedCornerShape(12.dp))
                                    .padding(horizontal = 14.dp, vertical = 14.dp)
                            ) {
                                Box(modifier = Modifier.weight(1f)) {
                                    if (input.isEmpty()) {
                                        Text(
                                            text = "请输入您的昵称（1~8个字）",
                                            fontSize = 15.5.sp,
                                            color = XiangqiColors.InkTertiary
                                        )
                                    }
                                    BasicTextField(
                                        value = input,
                                        onValueChange = { next ->
                                            input = next.take(8)
                                        },
                                        singleLine = true,
                                        textStyle = TextStyle(
                                            fontSize = 16.sp,
                                            fontWeight = FontWeight.Medium,
                                            color = XiangqiColors.InkPrimary
                                        ),
                                        cursorBrush = SolidColor(XiangqiColors.Vermilion),
                                        keyboardOptions = KeyboardOptions(imeAction = ImeAction.Done),
                                        keyboardActions = KeyboardActions(onDone = {
                                            if (isValid) onSaveNickname(trimmed)
                                        }),
                                        modifier = Modifier.fillMaxWidth()
                                    )
                                }
                                Text(
                                    text = "${trimmed.length}/8",
                                    fontSize = 12.sp,
                                    fontFamily = FontFamily.Monospace,
                                    color = XiangqiColors.InkTertiary
                                )
                            }

                            Row(
                                verticalAlignment = Alignment.CenterVertically,
                                horizontalArrangement = Arrangement.spacedBy(5.dp),
                                modifier = Modifier.padding(horizontal = 2.dp)
                            ) {
                                Icon(
                                    imageVector = Icons.Filled.Lightbulb,
                                    contentDescription = null,
                                    tint = XiangqiColors.GoldAccent,
                                    modifier = Modifier.size(14.dp)
                                )
                                Text(
                                    text = "将在人机对战与好友切磋中展示",
                                    fontSize = 12.sp,
                                    color = XiangqiColors.InkSecondary
                                )
                            }
                        }

                        Button(
                            onClick = { if (isValid) onSaveNickname(trimmed) },
                            enabled = isValid,
                            shape = RoundedCornerShape(13.dp),
                            colors = ButtonDefaults.buttonColors(
                                containerColor = XiangqiColors.Vermilion,
                                disabledContainerColor = XiangqiColors.InkTertiary.copy(alpha = 0.45f),
                                contentColor = Color.White,
                                disabledContentColor = Color.White.copy(alpha = 0.85f)
                            ),
                            modifier = Modifier
                                .fillMaxWidth()
                                .height(50.dp)
                        ) {
                            Text("进入游戏", fontSize = 17.sp, fontWeight = FontWeight.Bold, letterSpacing = 1.5.sp)
                            Spacer(Modifier.width(8.dp))
                            Icon(Icons.AutoMirrored.Filled.ArrowForward, contentDescription = null, modifier = Modifier.size(18.dp))
                        }
                    }
                }
            }

            SignatureFooter()
        }
    }
}
