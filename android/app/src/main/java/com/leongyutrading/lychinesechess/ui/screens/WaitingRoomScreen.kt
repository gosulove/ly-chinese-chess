package com.leongyutrading.lychinesechess.ui.screens

import androidx.compose.animation.core.LinearEasing
import androidx.compose.animation.core.RepeatMode
import androidx.compose.animation.core.animateFloat
import androidx.compose.animation.core.infiniteRepeatable
import androidx.compose.animation.core.rememberInfiniteTransition
import androidx.compose.animation.core.tween
import androidx.compose.foundation.Canvas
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
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Cancel
import androidx.compose.material.icons.filled.CheckCircle
import androidx.compose.material.icons.filled.ContentCopy
import androidx.compose.material.icons.filled.Schedule
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.PathEffect
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.drawscope.rotate
import androidx.compose.ui.platform.LocalClipboardManager
import androidx.compose.ui.text.AnnotatedString
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.leongyutrading.lychinesechess.core.service.OnlineConnectionState
import com.leongyutrading.lychinesechess.ui.theme.ChineseFramedCard
import com.leongyutrading.lychinesechess.ui.theme.CircleBackButton
import com.leongyutrading.lychinesechess.ui.theme.ConnectionStatusBadge
import com.leongyutrading.lychinesechess.ui.theme.MiniPieceToken
import com.leongyutrading.lychinesechess.ui.theme.RicePaperBackground
import com.leongyutrading.lychinesechess.ui.theme.XiangqiColors
import com.leongyutrading.lychinesechess.viewmodel.OnlineGameController
import com.leongyutrading.lychinesechess.viewmodel.OnlineGameUiState
import kotlinx.coroutines.delay

@Composable
fun WaitingRoomScreen(
    uiState: OnlineGameUiState,
    controller: OnlineGameController,
    onCancel: () -> Unit
) {
    val clipboard = LocalClipboardManager.current
    var copied by remember { mutableStateOf(false) }

    LaunchedEffect(copied) {
        if (copied) {
            delay(1800)
            copied = false
        }
    }

    DisposableEffect(Unit) {
        onDispose {
            val latest = controller.uiState.value
            if (latest.isWaitingForOpponent && !latest.isInActiveMatch) {
                controller.cancelWaitingAndLeave()
            }
        }
    }

    val infiniteTransition = rememberInfiniteTransition(label = "waiting_halo")
    val angle by infiniteTransition.animateFloat(
        initialValue = 0f,
        targetValue = 360f,
        animationSpec = infiniteRepeatable(
            animation = tween(durationMillis = 7500, easing = LinearEasing),
            repeatMode = RepeatMode.Restart
        ),
        label = "halo_angle"
    )

    RicePaperBackground(showBambooAccents = true) {
        Column(
            modifier = Modifier
                .fillMaxSize()
                .statusBarsPadding()
                .navigationBarsPadding(),
            horizontalAlignment = Alignment.CenterHorizontally
        ) {
            Row(
                verticalAlignment = Alignment.CenterVertically,
                modifier = Modifier
                    .widthIn(max = 560.dp)
                    .fillMaxWidth()
                    .padding(horizontal = 16.dp, vertical = 8.dp)
            ) {
                CircleBackButton(onClick = {
                    controller.cancelWaitingAndLeave()
                    onCancel()
                })
                Spacer(Modifier.weight(1f))
                Text(
                    text = "等待好友加入",
                    fontSize = 20.sp,
                    fontWeight = FontWeight.Bold,
                    fontFamily = FontFamily.Serif,
                    color = XiangqiColors.InkPrimary
                )
                Spacer(Modifier.weight(1f))
                ConnectionStatusBadge(
                    state = uiState.connectionState,
                    connectedLabel = "已连接",
                    onClick = {
                        if (uiState.connectionState != OnlineConnectionState.CONNECTED) {
                            controller.reconnect()
                        }
                    }
                )
            }

            Spacer(Modifier.weight(1f))

            ChineseFramedCard(
                fillColor = XiangqiColors.CardBg,
                borderColor = XiangqiColors.CardSelectedBorder,
                cornerRadius = 18.dp,
                modifier = Modifier
                    .padding(horizontal = 22.dp)
                    .widthIn(max = 480.dp)
                    .fillMaxWidth()
            ) {
                Column(
                    horizontalAlignment = Alignment.CenterHorizontally,
                    verticalArrangement = Arrangement.spacedBy(16.dp),
                    modifier = Modifier
                        .fillMaxWidth()
                        .padding(horizontal = 22.dp, vertical = 28.dp)
                ) {
                    // 旋转金色光环与中央「帅」木子
                    Box(contentAlignment = Alignment.Center, modifier = Modifier.size(120.dp)) {
                        Canvas(modifier = Modifier.fillMaxSize()) {
                            drawCircle(
                                color = XiangqiColors.CardBorder.copy(alpha = 0.6f),
                                radius = size.minDimension * 0.48f,
                                style = Stroke(width = 1.5.dp.toPx())
                            )
                            rotate(degrees = angle) {
                                drawArc(
                                    brush = Brush.sweepGradient(
                                        listOf(
                                            XiangqiColors.GoldAccent.copy(alpha = 0.08f),
                                            XiangqiColors.GoldHighlight,
                                            XiangqiColors.Vermilion.copy(alpha = 0.72f)
                                        )
                                    ),
                                    startAngle = 0f,
                                    sweepAngle = 230f,
                                    useCenter = false,
                                    style = Stroke(width = 3.5.dp.toPx(), cap = StrokeCap.Round)
                                )
                            }
                            rotate(degrees = -angle * 0.5f) {
                                drawCircle(
                                    color = XiangqiColors.CardSelectedBorder.copy(alpha = 0.45f),
                                    radius = size.minDimension * 0.36f,
                                    style = Stroke(
                                        width = 1.4.dp.toPx(),
                                        pathEffect = PathEffect.dashPathEffect(floatArrayOf(10f, 8f), 0f)
                                    )
                                )
                            }
                        }
                        MiniPieceToken(character = "帅", isRed = true, size = 56.dp)
                    }

                    Column(
                        horizontalAlignment = Alignment.CenterHorizontally,
                        verticalArrangement = Arrangement.spacedBy(8.dp)
                    ) {
                        Text(
                            text = "已创建房间 · 执红先手",
                            fontSize = 13.5.sp,
                            fontWeight = FontWeight.SemiBold,
                            color = XiangqiColors.Vermilion,
                            modifier = Modifier
                                .clip(RoundedCornerShape(50))
                                .background(XiangqiColors.ParchmentTint)
                                .padding(horizontal = 14.dp, vertical = 6.dp)
                        )

                        Row(
                            verticalAlignment = Alignment.CenterVertically,
                            horizontalArrangement = Arrangement.spacedBy(5.dp),
                            modifier = Modifier
                                .clip(RoundedCornerShape(50))
                                .background(XiangqiColors.CardBg)
                                .border(1.dp, XiangqiColors.CardSelectedBorder.copy(alpha = 0.55f), RoundedCornerShape(50))
                                .padding(horizontal = 13.dp, vertical = 5.dp)
                        ) {
                            Icon(
                                imageVector = Icons.Filled.Schedule,
                                contentDescription = null,
                                tint = XiangqiColors.BoardLine,
                                modifier = Modifier.size(14.dp)
                            )
                            Text(
                                text = uiState.activeTimeControl.summaryText,
                                fontSize = 12.5.sp,
                                fontWeight = FontWeight.SemiBold,
                                color = XiangqiColors.InkPrimary
                            )
                        }
                    }

                    Column(horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(4.dp)) {
                        Text("房间号", fontSize = 14.sp, color = XiangqiColors.InkSecondary)
                        Text(
                            text = uiState.roomCode.ifEmpty { "----" },
                            fontSize = 46.sp,
                            fontWeight = FontWeight.ExtraBold,
                            letterSpacing = 6.sp,
                            color = XiangqiColors.Vermilion
                        )
                    }

                    Row(
                        verticalAlignment = Alignment.CenterVertically,
                        horizontalArrangement = Arrangement.spacedBy(6.dp),
                        modifier = Modifier
                            .clip(RoundedCornerShape(50))
                            .background(XiangqiColors.ParchmentTint)
                            .border(1.dp, XiangqiColors.CardSelectedBorder.copy(alpha = 0.65f), RoundedCornerShape(50))
                            .clickable(enabled = uiState.roomCode.isNotEmpty()) {
                                clipboard.setText(AnnotatedString(uiState.roomCode))
                                copied = true
                            }
                            .padding(horizontal = 18.dp, vertical = 9.dp)
                    ) {
                        Icon(
                            imageVector = if (copied) Icons.Filled.CheckCircle else Icons.Filled.ContentCopy,
                            contentDescription = null,
                            tint = if (copied) XiangqiColors.JadeGreen else XiangqiColors.BoardLine,
                            modifier = Modifier.size(16.dp)
                        )
                        Text(
                            text = if (copied) "已复制房号" else "复制房号",
                            fontSize = 14.sp,
                            fontWeight = FontWeight.SemiBold,
                            color = XiangqiColors.InkPrimary
                        )
                    }

                    Column(horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(6.dp)) {
                        Text("等待好友加入中...", fontSize = 17.sp, fontWeight = FontWeight.Bold, color = XiangqiColors.InkPrimary)
                        Text(
                            text = "请将 4 位房间号发送给好友，对方加入后将自动开局",
                            fontSize = 13.sp,
                            lineHeight = 19.sp,
                            textAlign = TextAlign.Center,
                            color = XiangqiColors.InkSecondary
                        )
                    }

                    Row(
                        verticalAlignment = Alignment.CenterVertically,
                        horizontalArrangement = Arrangement.Center,
                        modifier = Modifier
                            .fillMaxWidth()
                            .clip(RoundedCornerShape(12.dp))
                            .background(XiangqiColors.CardBg)
                            .border(1.2.dp, XiangqiColors.Vermilion.copy(alpha = 0.5f), RoundedCornerShape(12.dp))
                            .clickable {
                                controller.cancelWaitingAndLeave()
                                onCancel()
                            }
                            .padding(vertical = 13.dp)
                    ) {
                        Icon(Icons.Filled.Cancel, contentDescription = null, tint = XiangqiColors.Vermilion, modifier = Modifier.size(18.dp))
                        Spacer(Modifier.width(6.dp))
                        Text("取消等待", fontSize = 15.5.sp, fontWeight = FontWeight.SemiBold, color = XiangqiColors.Vermilion)
                    }
                }
            }

            Spacer(Modifier.weight(1f))
        }
    }
}
