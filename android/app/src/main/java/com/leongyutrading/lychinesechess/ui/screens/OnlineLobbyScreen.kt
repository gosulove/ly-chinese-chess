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
import androidx.compose.foundation.layout.imePadding
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.BasicTextField
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.Login
import androidx.compose.material.icons.filled.AddCircle
import androidx.compose.material.icons.filled.ContentCopy
import androidx.compose.material.icons.filled.Devices
import androidx.compose.material.icons.filled.GridView
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.draw.clip
import androidx.compose.ui.focus.FocusRequester
import androidx.compose.ui.focus.focusRequester
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalClipboardManager
import androidx.compose.ui.text.AnnotatedString
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.leongyutrading.lychinesechess.core.model.OnlineTimeControl
import com.leongyutrading.lychinesechess.core.model.PieceColor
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
fun OnlineLobbyScreen(
    uiState: OnlineGameUiState,
    controller: OnlineGameController,
    onBack: () -> Unit
) {
    var roomDigits by remember { mutableStateOf("") }
    var copiedRoom by remember { mutableStateOf(false) }
    val focusRequester = remember { FocusRequester() }
    val clipboard = LocalClipboardManager.current

    LaunchedEffect(Unit) {
        controller.ensureConnected()
    }
    LaunchedEffect(copiedRoom) {
        if (copiedRoom) {
            delay(1600)
            copiedRoom = false
        }
    }

    RicePaperBackground(showBambooAccents = true) {
        Column(
            modifier = Modifier
                .fillMaxSize()
                .statusBarsPadding()
                .navigationBarsPadding()
                .imePadding(),
            horizontalAlignment = Alignment.CenterHorizontally
        ) {
            // 顶部栏
            Row(
                verticalAlignment = Alignment.CenterVertically,
                modifier = Modifier
                    .widthIn(max = 560.dp)
                    .fillMaxWidth()
                    .padding(horizontal = 16.dp, vertical = 8.dp)
            ) {
                CircleBackButton(onClick = {
                    controller.disconnectCompletely()
                    onBack()
                })
                Spacer(Modifier.weight(1f))
                Text(
                    text = "好友切磋",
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

            Column(
                horizontalAlignment = Alignment.CenterHorizontally,
                verticalArrangement = Arrangement.spacedBy(14.dp),
                modifier = Modifier
                    .weight(1f)
                    .widthIn(max = 540.dp)
                    .fillMaxWidth()
                    .verticalScroll(rememberScrollState())
                    .padding(start = 20.dp, end = 20.dp, top = 8.dp, bottom = 24.dp)
            ) {
                if (!uiState.lobbyErrorMessage.isNullOrEmpty()) {
                    Row(
                        modifier = Modifier
                            .fillMaxWidth()
                            .clip(RoundedCornerShape(11.dp))
                            .background(XiangqiColors.LossBadgeFill)
                            .border(1.dp, XiangqiColors.Vermilion.copy(alpha = 0.35f), RoundedCornerShape(11.dp))
                            .padding(horizontal = 14.dp, vertical = 10.dp)
                    ) {
                        Text(uiState.lobbyErrorMessage, fontSize = 13.sp, fontWeight = FontWeight.Medium, color = XiangqiColors.Vermilion)
                    }
                }

                // 朱红卡片：创建房间
                ChineseFramedCard(
                    fillColor = XiangqiColors.CardBlushFill,
                    borderColor = XiangqiColors.Vermilion.copy(alpha = 0.85f),
                    cornerRadius = 18.dp,
                    modifier = Modifier.fillMaxWidth()
                ) {
                    Column(
                        verticalArrangement = Arrangement.spacedBy(12.dp),
                        modifier = Modifier.padding(horizontal = 18.dp, vertical = 16.dp)
                    ) {
                        Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                            Icon(Icons.Filled.GridView, contentDescription = null, tint = XiangqiColors.Vermilion, modifier = Modifier.size(20.dp))
                            Text("创建房间", fontSize = 20.sp, fontWeight = FontWeight.Bold, fontFamily = FontFamily.Serif, color = XiangqiColors.InkPrimary)
                        }
                        Text("自定义局时与步时，执红先手等待好友加入", fontSize = 13.5.sp, color = XiangqiColors.InkSecondary)

                        // 局时（总时间）与步时（每步）紧凑胶囊单选
                        Column(
                            verticalArrangement = Arrangement.spacedBy(10.dp),
                            modifier = Modifier
                                .fillMaxWidth()
                                .clip(RoundedCornerShape(13.dp))
                                .background(XiangqiColors.ParchmentTint.copy(alpha = 0.85f))
                                .border(1.dp, XiangqiColors.CardBorder, RoundedCornerShape(13.dp))
                                .padding(horizontal = 11.dp, vertical = 10.dp)
                        ) {
                            TimeControlSelectorRow(
                                title = "局时（总时间）",
                                options = OnlineTimeControl.TOTAL_PRESETS,
                                selectedValue = uiState.selectedTimeControl.totalTimeSeconds,
                                labelFor = OnlineTimeControl::totalLabel,
                                onSelect = controller::selectTotalTime
                            )
                            TimeControlSelectorRow(
                                title = "步时（每步）",
                                options = OnlineTimeControl.MOVE_PRESETS,
                                selectedValue = uiState.selectedTimeControl.moveTimeSeconds,
                                labelFor = OnlineTimeControl::moveLabel,
                                onSelect = controller::selectMoveTime
                            )
                        }

                        Row(
                            verticalAlignment = Alignment.CenterVertically,
                            modifier = Modifier
                                .fillMaxWidth()
                                .clip(RoundedCornerShape(50))
                                .background(XiangqiColors.ParchmentTint)
                                .border(1.dp, XiangqiColors.CardBorder, RoundedCornerShape(50))
                                .padding(horizontal = 16.dp, vertical = 10.dp)
                        ) {
                            Text("我的房间号：", fontSize = 14.5.sp, color = XiangqiColors.InkSecondary)
                            Text(
                                text = uiState.roomCode.ifEmpty { "----" },
                                fontSize = 23.sp,
                                fontWeight = FontWeight.Bold,
                                letterSpacing = 3.sp,
                                color = if (uiState.roomCode.isEmpty()) XiangqiColors.Vermilion.copy(alpha = 0.45f) else XiangqiColors.Vermilion
                            )
                            Spacer(Modifier.weight(1f))
                            Row(
                                verticalAlignment = Alignment.CenterVertically,
                                horizontalArrangement = Arrangement.spacedBy(4.dp),
                                modifier = Modifier
                                    .clip(RoundedCornerShape(50))
                                    .background(XiangqiColors.CardBg)
                                    .border(1.dp, XiangqiColors.CardBorder, RoundedCornerShape(50))
                                    .clickable(enabled = uiState.roomCode.isNotEmpty()) {
                                        clipboard.setText(AnnotatedString(uiState.roomCode))
                                        copiedRoom = true
                                    }
                                    .padding(horizontal = 11.dp, vertical = 6.dp)
                            ) {
                                Icon(Icons.Filled.ContentCopy, contentDescription = null, tint = XiangqiColors.InkSecondary, modifier = Modifier.size(13.dp))
                                Text(if (copiedRoom) "已复制" else "复制", fontSize = 12.sp, fontWeight = FontWeight.Medium, color = XiangqiColors.InkPrimary)
                            }
                        }

                        Button(
                            onClick = { controller.createRoom() },
                            enabled = !uiState.isSubmittingRoomAction,
                            shape = RoundedCornerShape(12.dp),
                            colors = ButtonDefaults.buttonColors(containerColor = XiangqiColors.Vermilion, contentColor = Color.White),
                            modifier = Modifier.fillMaxWidth().height(48.dp)
                        ) {
                            if (uiState.isSubmittingRoomAction && uiState.mySide == PieceColor.RED) {
                                CircularProgressIndicator(color = Color.White, strokeWidth = 2.dp, modifier = Modifier.size(18.dp))
                            } else {
                                Icon(Icons.Filled.AddCircle, contentDescription = null, modifier = Modifier.size(18.dp))
                            }
                            Spacer(Modifier.width(8.dp))
                            Text("创建房间并等待", fontSize = 16.sp, fontWeight = FontWeight.Bold)
                        }
                    }
                }

                // 金棕卡片：加入房间（4 个独立数字框）
                ChineseFramedCard(
                    fillColor = XiangqiColors.CardBg,
                    borderColor = XiangqiColors.CardSelectedBorder,
                    cornerRadius = 18.dp,
                    modifier = Modifier.fillMaxWidth()
                ) {
                    Column(
                        verticalArrangement = Arrangement.spacedBy(12.dp),
                        modifier = Modifier.padding(horizontal = 18.dp, vertical = 16.dp)
                    ) {
                        Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                            MiniPieceToken("将", isRed = false, size = 26.dp)
                            Text("加入房间", fontSize = 20.sp, fontWeight = FontWeight.Bold, fontFamily = FontFamily.Serif, color = XiangqiColors.InkPrimary)
                        }
                        Text("输入好友发来的 4 位房间号，执黑后手开局", fontSize = 13.5.sp, color = XiangqiColors.InkSecondary)

                        // 4 个独立数字输入框
                        Box(modifier = Modifier.fillMaxWidth()) {
                            BasicTextField(
                                value = roomDigits,
                                onValueChange = { next ->
                                    roomDigits = next.filter { it.isDigit() }.take(4)
                                },
                                keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Number),
                                modifier = Modifier
                                    .focusRequester(focusRequester)
                                    .size(1.dp)
                                    .alpha(0f)
                            )

                            Row(
                                horizontalArrangement = Arrangement.spacedBy(12.dp),
                                modifier = Modifier
                                    .fillMaxWidth()
                                    .clickable { focusRequester.requestFocus() }
                            ) {
                                for (i in 0 until 4) {
                                    val ch = roomDigits.getOrNull(i)?.toString() ?: ""
                                    val isCurrent = i == roomDigits.length.coerceAtMost(3)
                                    Box(
                                        contentAlignment = Alignment.Center,
                                        modifier = Modifier
                                            .weight(1f)
                                            .height(56.dp)
                                            .clip(RoundedCornerShape(12.dp))
                                            .background(XiangqiColors.ParchmentTint.copy(alpha = 0.75f))
                                            .border(
                                                width = if (isCurrent) 2.dp else 1.2.dp,
                                                color = if (isCurrent) XiangqiColors.CardSelectedBorder else XiangqiColors.CardBorder,
                                                shape = RoundedCornerShape(12.dp)
                                            )
                                    ) {
                                        if (ch.isEmpty()) {
                                            Box(
                                                modifier = Modifier
                                                    .width(14.dp)
                                                    .height(2.dp)
                                                    .background(XiangqiColors.CardSelectedBorder.copy(alpha = 0.45f))
                                            )
                                        } else {
                                            Text(ch, fontSize = 26.sp, fontWeight = FontWeight.Bold, color = XiangqiColors.InkPrimary)
                                        }
                                    }
                                }
                            }
                        }

                        Button(
                            onClick = { controller.joinRoom(roomDigits) },
                            enabled = roomDigits.length == 4 && !uiState.isSubmittingRoomAction,
                            shape = RoundedCornerShape(12.dp),
                            colors = ButtonDefaults.buttonColors(
                                containerColor = Color(0xFFC28E49),
                                disabledContainerColor = XiangqiColors.CardSelectedBorder.copy(alpha = 0.48f),
                                contentColor = Color.White,
                                disabledContentColor = Color.White.copy(alpha = 0.85f)
                            ),
                            modifier = Modifier.fillMaxWidth().height(48.dp)
                        ) {
                            if (uiState.isSubmittingRoomAction && uiState.mySide == PieceColor.BLACK) {
                                CircularProgressIndicator(color = Color.White, strokeWidth = 2.dp, modifier = Modifier.size(18.dp))
                            } else {
                                Icon(Icons.AutoMirrored.Filled.Login, contentDescription = null, modifier = Modifier.size(18.dp))
                            }
                            Spacer(Modifier.width(8.dp))
                            Text("加入房间", fontSize = 16.sp, fontWeight = FontWeight.Bold)
                        }
                    }
                }

                Row(
                    verticalAlignment = Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.spacedBy(6.dp),
                    modifier = Modifier.padding(top = 2.dp, bottom = 8.dp)
                ) {
                    Icon(Icons.Filled.Devices, contentDescription = null, tint = XiangqiColors.InkTertiary, modifier = Modifier.size(15.dp))
                    Text("支持 iOS 与 Android 跨平台实时对战", fontSize = 12.5.sp, color = XiangqiColors.InkSecondary)
                }
            }
        }
    }
}

@Composable
private fun TimeControlSelectorRow(
    title: String,
    options: List<Int>,
    selectedValue: Int,
    labelFor: (Int) -> String,
    onSelect: (Int) -> Unit
) {
    Column(verticalArrangement = Arrangement.spacedBy(6.dp), modifier = Modifier.fillMaxWidth()) {
        Text(
            text = title,
            fontSize = 12.sp,
            fontWeight = FontWeight.SemiBold,
            color = XiangqiColors.InkSecondary
        )
        Row(
            horizontalArrangement = Arrangement.spacedBy(5.dp),
            modifier = Modifier.fillMaxWidth()
        ) {
            options.forEach { option ->
                val isSelected = option == selectedValue
                Box(
                    contentAlignment = Alignment.Center,
                    modifier = Modifier
                        .weight(1f)
                        .clip(RoundedCornerShape(50))
                        .background(if (isSelected) XiangqiColors.Vermilion else XiangqiColors.CardBg)
                        .border(
                            width = 1.dp,
                            color = if (isSelected) XiangqiColors.VermilionDark else XiangqiColors.CardBorder,
                            shape = RoundedCornerShape(50)
                        )
                        .clickable { onSelect(option) }
                        .padding(horizontal = 2.dp, vertical = 6.dp)
                ) {
                    Text(
                        text = labelFor(option),
                        fontSize = 11.5.sp,
                        fontWeight = if (isSelected) FontWeight.Bold else FontWeight.Medium,
                        color = if (isSelected) Color.White else XiangqiColors.InkPrimary,
                        maxLines = 1,
                        overflow = TextOverflow.Ellipsis
                    )
                }
            }
        }
    }
}
