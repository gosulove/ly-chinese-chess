package com.leongyutrading.lychinesechess.ui.screens

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.Undo
import androidx.compose.material.icons.filled.EmojiEvents
import androidx.compose.material.icons.filled.Flag
import androidx.compose.material.icons.filled.Handshake
import androidx.compose.material.icons.filled.Home
import androidx.compose.material.icons.filled.Refresh
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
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
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.leongyutrading.lychinesechess.core.model.GameStatus
import com.leongyutrading.lychinesechess.core.model.PieceColor
import com.leongyutrading.lychinesechess.core.model.PlayerMatchResult
import com.leongyutrading.lychinesechess.core.model.formatClock
import com.leongyutrading.lychinesechess.core.service.OnlineConnectionState
import com.leongyutrading.lychinesechess.ui.components.XiangqiBoardCanvas
import com.leongyutrading.lychinesechess.ui.theme.CheckmateSealBanner
import com.leongyutrading.lychinesechess.ui.theme.ChineseFramedCard
import com.leongyutrading.lychinesechess.ui.theme.CircleBackButton
import com.leongyutrading.lychinesechess.ui.theme.ConnectionStatusBadge
import com.leongyutrading.lychinesechess.ui.theme.MiniPieceToken
import com.leongyutrading.lychinesechess.ui.theme.ModalCloseButton
import com.leongyutrading.lychinesechess.ui.theme.RicePaperBackground
import com.leongyutrading.lychinesechess.ui.theme.XiangqiColors
import com.leongyutrading.lychinesechess.viewmodel.OnlineGameController
import com.leongyutrading.lychinesechess.viewmodel.OnlineGameUiState
import com.leongyutrading.lychinesechess.viewmodel.OnlineIncomingRequest
import com.leongyutrading.lychinesechess.viewmodel.OnlineSettlementSummary

@Composable
fun OnlineGameScreen(
    uiState: OnlineGameUiState,
    controller: OnlineGameController,
    onReturnToLobby: () -> Unit
) {
    var showExitConfirm by remember { mutableStateOf(false) }
    var showResignConfirm by remember { mutableStateOf(false) }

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
                    .widthIn(max = 620.dp)
                    .fillMaxWidth()
                    .padding(bottom = 8.dp),
                verticalArrangement = Arrangement.spacedBy(8.dp)
            ) {
                // 顶部栏：房间号 · 好友切磋 + 绿点「在线」
                Row(
                    verticalAlignment = Alignment.CenterVertically,
                    modifier = Modifier
                        .fillMaxWidth()
                        .padding(horizontal = 14.dp)
                        .padding(top = 4.dp)
                ) {
                    CircleBackButton(onClick = {
                        if (uiState.status.isFinished) {
                            controller.leaveMatchToLobby()
                            onReturnToLobby()
                        } else {
                            showExitConfirm = true
                        }
                    })
                    Spacer(Modifier.weight(1f))
                    Text(
                        text = "房间 ${uiState.roomCode} · 好友切磋",
                        fontSize = 17.5.sp,
                        fontWeight = FontWeight.Bold,
                        fontFamily = FontFamily.Serif,
                        color = XiangqiColors.InkPrimary,
                        maxLines = 1
                    )
                    Spacer(Modifier.weight(1f))
                    ConnectionStatusBadge(
                        state = if (uiState.connectionState == OnlineConnectionState.CONNECTED && uiState.opponentOnline) {
                            OnlineConnectionState.CONNECTED
                        } else {
                            OnlineConnectionState.DISCONNECTED
                        },
                        connectedLabel = "在线"
                    )
                }

                // 上方对手信息栏
                Box(modifier = Modifier.padding(horizontal = 14.dp)) {
                    PlayerStatusCard(
                        titlePrefix = "${uiState.opponentDisplayName} · ",
                        side = uiState.opponentSide,
                        subtitle = if (uiState.opponentOnline) {
                            if (uiState.activeTimeControl.hasTimeLimit) uiState.activeTimeControl.summaryText else "连线正常"
                        } else "对方已离线",
                        subtitleHighlight = !uiState.opponentOnline,
                        timerText = uiState.formattedOpponentTime,
                        isActive = !uiState.status.isFinished && uiState.sideToMove == uiState.opponentSide,
                        isLoading = false,
                        isBot = false,
                        stepTimerText = uiState.opponentStepTimeBadge,
                        timerUrgent = uiState.isOpponentTotalTimeUrgent,
                        stepTimerUrgent = uiState.isStepTimeUrgent
                    )
                }

                // 居中 9×10 放大版竹木棋盘（左右仅留 2dp，最大化横向占比）
                Box(
                    contentAlignment = Alignment.Center,
                    modifier = Modifier
                        .weight(1f)
                        .fillMaxWidth()
                        .padding(horizontal = 2.dp)
                ) {
                    XiangqiBoardCanvas(
                        squares = uiState.squares,
                        playerSide = uiState.mySide,
                        selectedPos = uiState.selectedPos,
                        legalTargets = uiState.legalTargets,
                        lastMove = uiState.lastMove,
                        hintMove = null,
                        captureEffect = uiState.activeCaptureEffect,
                        isInteractive = uiState.isMyTurn,
                        onTap = controller::handleTap,
                        onSelect = controller::selectPiece,
                        onDragMove = { f, t -> controller.attemptDragMove(f, t) }
                    )

                    if (uiState.showCheckBanner) {
                        Box(
                            modifier = Modifier
                                .shadow(8.dp, RoundedCornerShape(50))
                                .clip(RoundedCornerShape(50))
                                .background(
                                    Brush.verticalGradient(
                                        listOf(XiangqiColors.VermilionBright, XiangqiColors.VermilionDark)
                                    )
                                )
                                .padding(horizontal = 28.dp, vertical = 10.dp)
                        ) {
                            Text("将军！", fontSize = 26.sp, fontWeight = FontWeight.Bold, fontFamily = FontFamily.Serif, color = Color.White)
                        }
                    }
                }

                Column(
                    verticalArrangement = Arrangement.spacedBy(8.dp),
                    modifier = Modifier
                        .fillMaxWidth()
                        .padding(horizontal = 14.dp)
                ) {
                    // 下方我方信息栏
                    PlayerStatusCard(
                        titlePrefix = "${uiState.myDisplayName} · ",
                        side = uiState.mySide,
                        subtitle = if (uiState.activeTimeControl.totalTimeSeconds > 0) {
                            "我方执${uiState.mySide.shortName} · 局时倒计时"
                        } else {
                            "我方执${uiState.mySide.shortName} · 累计用时"
                        },
                        subtitleHighlight = false,
                        timerText = uiState.formattedMyTime,
                        isActive = !uiState.status.isFinished && uiState.sideToMove == uiState.mySide,
                        isLoading = false,
                        isBot = false,
                        stepTimerText = uiState.myStepTimeBadge,
                        timerUrgent = uiState.isMyTotalTimeUrgent,
                        stepTimerUrgent = uiState.isStepTimeUrgent
                    )

                    // 连续 25 步无吃子僵持轻提示（点击可发起求和）
                    if (uiState.showStalemateDrawHint) {
                        Row(
                            verticalAlignment = Alignment.CenterVertically,
                            horizontalArrangement = Arrangement.Center,
                            modifier = Modifier
                                .fillMaxWidth()
                                .clip(RoundedCornerShape(50))
                                .background(XiangqiColors.ParchmentTint)
                                .border(1.dp, XiangqiColors.CardSelectedBorder.copy(alpha = 0.8f), RoundedCornerShape(50))
                                .clickable(enabled = uiState.canRequestDraw) { controller.requestDraw() }
                                .padding(horizontal = 12.dp, vertical = 6.dp)
                        ) {
                            Icon(
                                imageVector = Icons.Filled.Handshake,
                                contentDescription = null,
                                tint = XiangqiColors.Vermilion,
                                modifier = Modifier.size(14.dp)
                            )
                            Spacer(Modifier.width(6.dp))
                            Text(
                                text = "已连续多步无吃子，点击可求和或继续对弈",
                                fontSize = 12.sp,
                                fontWeight = FontWeight.Medium,
                                color = XiangqiColors.InkPrimary,
                                maxLines = 1,
                                overflow = TextOverflow.Ellipsis
                            )
                        }
                    }

                    // 轮次提示（好友切磋无局势评估条与提示）
                    Row(
                        horizontalArrangement = Arrangement.Center,
                        modifier = Modifier.fillMaxWidth()
                    ) {
                        Row(
                            verticalAlignment = Alignment.CenterVertically,
                            horizontalArrangement = Arrangement.spacedBy(6.dp),
                            modifier = Modifier
                                .clip(RoundedCornerShape(50))
                                .background(XiangqiColors.ParchmentTint)
                                .border(1.dp, XiangqiColors.CardBorder, RoundedCornerShape(50))
                                .padding(horizontal = 16.dp, vertical = 5.dp)
                        ) {
                            Box(
                                modifier = Modifier
                                    .size(8.dp)
                                    .clip(CircleShape)
                                    .background(if (uiState.sideToMove == PieceColor.RED) XiangqiColors.Vermilion else XiangqiColors.BlackPieceText)
                            )
                            Text(
                                text = uiState.turnStatusText,
                                fontSize = 12.5.sp,
                                fontWeight = FontWeight.SemiBold,
                                color = if (uiState.status is GameStatus.Check) XiangqiColors.Vermilion else XiangqiColors.InkPrimary
                            )
                        }
                    }

                    // 底部三按钮：对局中为 请求悔棋/求和/认输；终局留盘复盘时提供 新局/结算/返回
                    Row(
                        horizontalArrangement = Arrangement.spacedBy(10.dp),
                        modifier = Modifier.fillMaxWidth()
                    ) {
                        if (uiState.status.isFinished) {
                            GameToolButton(
                                label = if (uiState.waitingForRematchReply) "等待确认" else "新局",
                                icon = Icons.Filled.Refresh,
                                enabled = uiState.opponentOnline && !uiState.waitingForRematchReply,
                                onClick = { controller.requestRematch() },
                                modifier = Modifier.weight(1f)
                            )
                            GameToolButton(
                                label = "结算",
                                icon = Icons.Filled.EmojiEvents,
                                enabled = uiState.settlement != null,
                                onClick = { controller.reopenSettlement() },
                                modifier = Modifier.weight(1f)
                            )
                            GameToolButton(
                                label = "返回",
                                icon = Icons.Filled.Home,
                                enabled = true,
                                onClick = {
                                    controller.leaveMatchToLobby()
                                    onReturnToLobby()
                                },
                                modifier = Modifier.weight(1f)
                            )
                        } else {
                            GameToolButton(
                                label = if (uiState.waitingForUndoReply) "等待回复" else "请求悔棋",
                                icon = Icons.AutoMirrored.Filled.Undo,
                                enabled = uiState.canRequestUndo,
                                onClick = { controller.requestUndo() },
                                modifier = Modifier.weight(1f)
                            )
                            GameToolButton(
                                label = if (uiState.waitingForDrawReply) "等待回复" else "求和",
                                icon = Icons.Filled.Handshake,
                                enabled = uiState.canRequestDraw,
                                onClick = { controller.requestDraw() },
                                modifier = Modifier.weight(1f)
                            )
                            GameToolButton(
                                label = "认输",
                                icon = Icons.Filled.Flag,
                                enabled = !uiState.status.isFinished,
                                onClick = { showResignConfirm = true },
                                modifier = Modifier.weight(1f)
                            )
                        }
                    }
                }
            }
        }

        // 顶部状态 Toast
        if (!uiState.toastMessage.isNullOrEmpty()) {
            Box(
                contentAlignment = Alignment.TopCenter,
                modifier = Modifier
                    .fillMaxSize()
                    .statusBarsPadding()
                    .padding(top = 56.dp, start = 20.dp, end = 20.dp)
            ) {
                Text(
                    text = uiState.toastMessage,
                    fontSize = 13.5.sp,
                    fontWeight = FontWeight.Medium,
                    color = XiangqiColors.InkPrimary,
                    modifier = Modifier
                        .shadow(6.dp, RoundedCornerShape(50))
                        .clip(RoundedCornerShape(50))
                        .background(XiangqiColors.CardBg)
                        .border(1.2.dp, XiangqiColors.CardSelectedBorder, RoundedCornerShape(50))
                        .padding(horizontal = 16.dp, vertical = 9.dp)
                )
            }
        }

        // 屏幕正中央醒目「绝杀」印章动效（停留 3 秒后自动弹出结算弹窗）
        CheckmateSealBanner(
            visible = uiState.showCheckmateBanner,
            subtitle = uiState.checkmateSubtitle,
            modifier = Modifier.align(Alignment.Center)
        )

        // 收到对方悔棋/求和/重开确认弹窗（参考设计稿 9）
        val req = uiState.incomingRequest
        if (req != null) {
            OnlineIncomingRequestModal(
                request = req,
                onReject = {
                    when (req) {
                        OnlineIncomingRequest.UNDO -> controller.respondToUndo(false)
                        OnlineIncomingRequest.DRAW -> controller.respondToDraw(false)
                        OnlineIncomingRequest.REMATCH -> controller.respondToRematch(false)
                    }
                },
                onAccept = {
                    when (req) {
                        OnlineIncomingRequest.UNDO -> controller.respondToUndo(true)
                        OnlineIncomingRequest.DRAW -> controller.respondToDraw(true)
                        OnlineIncomingRequest.REMATCH -> controller.respondToRematch(true)
                    }
                }
            )
        }

        // 好友切磋结算弹窗（参考设计稿 10，标注不计入 Elo，右上角 × 关闭后可留盘复盘）
        val summary = uiState.settlement
        if (uiState.showSettlementModal && summary != null && req == null) {
            OnlineSettlementModal(
                summary = summary,
                waitingForRematch = uiState.waitingForRematchReply,
                opponentOnline = uiState.opponentOnline,
                onRematch = { controller.requestRematch() },
                onReturnLobby = {
                    controller.leaveMatchToLobby()
                    onReturnToLobby()
                },
                onClose = { controller.dismissSettlement() }
            )
        }
    }

    if (showExitConfirm) {
        AlertDialog(
            onDismissRequest = { showExitConfirm = false },
            containerColor = XiangqiColors.CardBg,
            title = { Text("退出当前联机对局？", color = XiangqiColors.InkPrimary, fontWeight = FontWeight.Bold) },
            text = { Text("离开房间将中断当前好友切磋对局。", color = XiangqiColors.InkSecondary) },
            confirmButton = {
                TextButton(onClick = {
                    showExitConfirm = false
                    controller.leaveMatchToLobby()
                    onReturnToLobby()
                }) {
                    Text("确认退出", color = XiangqiColors.Vermilion, fontWeight = FontWeight.Bold)
                }
            },
            dismissButton = {
                TextButton(onClick = { showExitConfirm = false }) {
                    Text("继续对局", color = XiangqiColors.InkSecondary)
                }
            }
        )
    }

    if (showResignConfirm) {
        AlertDialog(
            onDismissRequest = { showResignConfirm = false },
            containerColor = XiangqiColors.CardBg,
            title = { Text("确认认输？", color = XiangqiColors.InkPrimary, fontWeight = FontWeight.Bold) },
            text = { Text("认输将直接结束本局，好友切磋不计入 Elo 评分。", color = XiangqiColors.InkSecondary) },
            confirmButton = {
                TextButton(onClick = {
                    showResignConfirm = false
                    controller.resign()
                }) {
                    Text("确认认输", color = XiangqiColors.Vermilion, fontWeight = FontWeight.Bold)
                }
            },
            dismissButton = {
                TextButton(onClick = { showResignConfirm = false }) {
                    Text("再想想", color = XiangqiColors.InkSecondary)
                }
            }
        )
    }
}

@Composable
private fun OnlineIncomingRequestModal(
    request: OnlineIncomingRequest,
    onReject: () -> Unit,
    onAccept: () -> Unit
) {
    val (title, body, acceptText) = when (request) {
        OnlineIncomingRequest.UNDO -> Triple("好友请求悔棋", "对方希望撤回上一步棋，是否同意？", "同意悔棋")
        OnlineIncomingRequest.DRAW -> Triple("好友请求求和", "对方提议本局握手言和，是否同意？", "同意求和")
        OnlineIncomingRequest.REMATCH -> Triple("好友邀请再来一局", "对方希望与您再切磋一局，是否接受？", "接受对局")
    }

    Box(
        contentAlignment = Alignment.Center,
        modifier = Modifier
            .fillMaxSize()
            .background(Color(0xFF282016).copy(alpha = 0.36f))
            .padding(24.dp)
    ) {
        ChineseFramedCard(
            fillColor = XiangqiColors.CardBg,
            borderColor = XiangqiColors.CardSelectedBorder,
            cornerRadius = 20.dp,
            modifier = Modifier.widthIn(max = 330.dp).fillMaxWidth()
        ) {
            Column(
                horizontalAlignment = Alignment.CenterHorizontally,
                verticalArrangement = Arrangement.spacedBy(16.dp),
                modifier = Modifier.padding(24.dp)
            ) {
                Box(
                    contentAlignment = Alignment.Center,
                    modifier = Modifier
                        .size(64.dp)
                        .clip(CircleShape)
                        .background(
                            Brush.radialGradient(listOf(XiangqiColors.PieceWoodLight, XiangqiColors.PieceWoodDark))
                        )
                        .border(1.6.dp, XiangqiColors.PieceRim, CircleShape)
                ) {
                    Icon(
                        imageVector = if (request == OnlineIncomingRequest.REMATCH) Icons.Filled.Refresh else Icons.Filled.Handshake,
                        contentDescription = null,
                        tint = XiangqiColors.BoardLine,
                        modifier = Modifier.size(28.dp)
                    )
                }

                Text(title, fontSize = 22.sp, fontWeight = FontWeight.Bold, fontFamily = FontFamily.Serif, color = XiangqiColors.InkPrimary)
                Text(body, fontSize = 14.sp, textAlign = TextAlign.Center, color = XiangqiColors.InkSecondary)

                HorizontalDivider(color = XiangqiColors.CardBorder)

                Row(horizontalArrangement = Arrangement.spacedBy(12.dp), modifier = Modifier.fillMaxWidth()) {
                    Box(
                        contentAlignment = Alignment.Center,
                        modifier = Modifier
                            .weight(1f)
                            .clip(RoundedCornerShape(11.dp))
                            .background(XiangqiColors.ParchmentTint)
                            .border(1.dp, XiangqiColors.CardBorder, RoundedCornerShape(11.dp))
                            .clickable(onClick = onReject)
                            .padding(vertical = 12.dp)
                    ) {
                        Text("拒绝", fontSize = 15.5.sp, fontWeight = FontWeight.SemiBold, color = XiangqiColors.InkPrimary)
                    }
                    Box(
                        contentAlignment = Alignment.Center,
                        modifier = Modifier
                            .weight(1f)
                            .clip(RoundedCornerShape(11.dp))
                            .background(XiangqiColors.Vermilion)
                            .clickable(onClick = onAccept)
                            .padding(vertical = 12.dp)
                    ) {
                        Text(acceptText, fontSize = 15.5.sp, fontWeight = FontWeight.Bold, color = Color.White)
                    }
                }
            }
        }
    }
}

@Composable
private fun OnlineSettlementModal(
    summary: OnlineSettlementSummary,
    waitingForRematch: Boolean,
    opponentOnline: Boolean,
    onRematch: () -> Unit,
    onReturnLobby: () -> Unit,
    onClose: () -> Unit
) {
    val (badgeChar, badgeColor) = when (summary.playerResult) {
        PlayerMatchResult.WIN -> "胜" to XiangqiColors.Vermilion
        PlayerMatchResult.LOSS -> "负" to XiangqiColors.BoardLine
        PlayerMatchResult.DRAW -> "和" to XiangqiColors.GoldAccent
    }
    val headline = if (summary.winner != null) {
        "${summary.winner.displayName}胜 · ${summary.reason.title}"
    } else {
        "双方和棋 · ${summary.reason.title}"
    }
    val redTag = when (summary.winner) { PieceColor.RED -> "胜"; PieceColor.BLACK -> "负"; null -> "和" }
    val blackTag = when (summary.winner) { PieceColor.BLACK -> "胜"; PieceColor.RED -> "负"; null -> "和" }

    Box(
        contentAlignment = Alignment.Center,
        modifier = Modifier
            .fillMaxSize()
            .background(Color(0xFF282016).copy(alpha = 0.36f))
            .padding(22.dp)
    ) {
        ChineseFramedCard(
            fillColor = XiangqiColors.CardBg,
            borderColor = XiangqiColors.CardSelectedBorder,
            cornerRadius = 20.dp,
            modifier = Modifier.widthIn(max = 350.dp).fillMaxWidth()
        ) {
            Box(modifier = Modifier.fillMaxWidth()) {
                ModalCloseButton(
                    onClick = onClose,
                    modifier = Modifier
                        .align(Alignment.TopEnd)
                        .padding(14.dp)
                )

                Column(
                    horizontalAlignment = Alignment.CenterHorizontally,
                    verticalArrangement = Arrangement.spacedBy(14.dp),
                    modifier = Modifier.padding(22.dp)
                ) {
                Box(
                    contentAlignment = Alignment.Center,
                    modifier = Modifier
                        .size(76.dp)
                        .shadow(6.dp, CircleShape)
                        .clip(CircleShape)
                        .background(badgeColor)
                        .border(3.dp, XiangqiColors.PieceWoodLight, CircleShape)
                ) {
                    Text(badgeChar, fontSize = 34.sp, fontWeight = FontWeight.Bold, fontFamily = FontFamily.Serif, color = XiangqiColors.PieceWoodLight)
                }

                Text(headline, fontSize = 24.sp, fontWeight = FontWeight.Bold, fontFamily = FontFamily.Serif, color = XiangqiColors.Vermilion)
                Text("房间 ${summary.roomCode} · 共 ${summary.totalRounds} 回合 · 用时 ${formatClock(summary.durationSeconds)}", fontSize = 12.5.sp, color = XiangqiColors.InkSecondary)

                Text(
                    text = "好友切磋不计入 Elo 评分",
                    fontSize = 12.5.sp,
                    fontWeight = FontWeight.SemiBold,
                    color = XiangqiColors.BoardLine,
                    modifier = Modifier
                        .clip(RoundedCornerShape(50))
                        .background(XiangqiColors.ParchmentTint)
                        .padding(horizontal = 14.dp, vertical = 6.dp)
                )

                Row(horizontalArrangement = Arrangement.spacedBy(10.dp), modifier = Modifier.fillMaxWidth()) {
                    SideResultChip("帅", true, "执红($redTag) · ${summary.redName}", Modifier.weight(1f))
                    SideResultChip("将", false, "执黑($blackTag) · ${summary.blackName}", Modifier.weight(1f))
                }

                Button(
                    onClick = onRematch,
                    enabled = opponentOnline && !waitingForRematch,
                    shape = RoundedCornerShape(12.dp),
                    colors = ButtonDefaults.buttonColors(
                        containerColor = XiangqiColors.Vermilion,
                        disabledContainerColor = XiangqiColors.InkTertiary.copy(alpha = 0.5f),
                        contentColor = Color.White
                    ),
                    modifier = Modifier.fillMaxWidth().height(48.dp)
                ) {
                    if (waitingForRematch) {
                        CircularProgressIndicator(color = Color.White, strokeWidth = 2.dp, modifier = Modifier.size(16.dp))
                        Spacer(Modifier.width(8.dp))
                        Text("等待对方确认再来一局...", fontSize = 15.sp, fontWeight = FontWeight.Bold)
                    } else {
                        Icon(Icons.Filled.Refresh, contentDescription = null, modifier = Modifier.size(18.dp))
                        Spacer(Modifier.width(6.dp))
                        Text("再来一局", fontSize = 16.sp, fontWeight = FontWeight.Bold)
                    }
                }

                Row(
                    verticalAlignment = Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.Center,
                    modifier = Modifier
                        .fillMaxWidth()
                        .clip(RoundedCornerShape(12.dp))
                        .background(XiangqiColors.CardBg)
                        .border(1.2.dp, XiangqiColors.CardSelectedBorder.copy(alpha = 0.75f), RoundedCornerShape(12.dp))
                        .clickable(onClick = onReturnLobby)
                        .padding(vertical = 12.dp)
                ) {
                    Icon(Icons.Filled.Home, contentDescription = null, tint = XiangqiColors.InkPrimary, modifier = Modifier.size(18.dp))
                    Spacer(Modifier.width(6.dp))
                    Text("返回大厅", fontSize = 15.5.sp, fontWeight = FontWeight.SemiBold, color = XiangqiColors.InkPrimary)
                }
            }
            }
        }
    }
}

@Composable
private fun SideResultChip(pieceChar: String, isRed: Boolean, text: String, modifier: Modifier = Modifier) {
    Row(
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(5.dp),
        modifier = modifier
            .clip(RoundedCornerShape(10.dp))
            .background(XiangqiColors.ParchmentTint.copy(alpha = 0.65f))
            .border(1.dp, XiangqiColors.CardBorder, RoundedCornerShape(10.dp))
            .padding(horizontal = 8.dp, vertical = 8.dp)
    ) {
        MiniPieceToken(pieceChar, isRed = isRed, size = 22.dp)
        Text(text, fontSize = 11.5.sp, fontWeight = FontWeight.Medium, color = XiangqiColors.InkPrimary, maxLines = 1, overflow = TextOverflow.Ellipsis)
    }
}
