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
import androidx.compose.material.icons.automirrored.filled.VolumeOff
import androidx.compose.material.icons.automirrored.filled.VolumeUp
import androidx.compose.material.icons.filled.EmojiEvents
import androidx.compose.material.icons.filled.Flag
import androidx.compose.material.icons.filled.Handshake
import androidx.compose.material.icons.filled.Lightbulb
import androidx.compose.material.icons.filled.Memory
import androidx.compose.material.icons.filled.Person
import androidx.compose.material.icons.filled.Refresh
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.leongyutrading.lychinesechess.core.model.GameStatus
import com.leongyutrading.lychinesechess.core.model.MatchRecord
import com.leongyutrading.lychinesechess.core.model.PieceColor
import com.leongyutrading.lychinesechess.core.model.PlayerMatchResult
import com.leongyutrading.lychinesechess.core.model.RankTier
import com.leongyutrading.lychinesechess.core.model.formatClock
import com.leongyutrading.lychinesechess.core.service.PlayerProfileState
import com.leongyutrading.lychinesechess.ui.components.XiangqiBoardCanvas
import com.leongyutrading.lychinesechess.ui.theme.CheckmateSealBanner
import com.leongyutrading.lychinesechess.ui.theme.ChineseFramedCard
import com.leongyutrading.lychinesechess.ui.theme.CircleBackButton
import com.leongyutrading.lychinesechess.ui.theme.ModalCloseButton
import com.leongyutrading.lychinesechess.ui.theme.RicePaperBackground
import com.leongyutrading.lychinesechess.ui.theme.XiangqiColors
import com.leongyutrading.lychinesechess.viewmodel.AIGameController
import com.leongyutrading.lychinesechess.viewmodel.AIGameUiState

@Composable
fun AIGameScreen(
    uiState: AIGameUiState,
    profile: PlayerProfileState,
    controller: AIGameController,
    onToggleSound: () -> Unit,
    onOpenStats: () -> Unit,
    onBackHome: () -> Unit
) {
    var showNewGameConfirm by remember { mutableStateOf(false) }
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
                // 顶部栏：返回 + 人机对战·难度 + 局面评估胶囊 + 音效开关
                Row(
                    verticalAlignment = Alignment.CenterVertically,
                    modifier = Modifier
                        .fillMaxWidth()
                        .padding(horizontal = 14.dp)
                        .padding(top = 4.dp)
                ) {
                    CircleBackButton(onClick = {
                        controller.stop()
                        onBackHome()
                    })
                    Spacer(Modifier.weight(1f))
                    Text(
                        text = "人机对战 · ${uiState.difficulty.title}",
                        fontSize = 18.sp,
                        fontWeight = FontWeight.Bold,
                        fontFamily = FontFamily.Serif,
                        color = XiangqiColors.InkPrimary
                    )
                    Spacer(Modifier.weight(1f))
                    Row(
                        verticalAlignment = Alignment.CenterVertically,
                        horizontalArrangement = Arrangement.spacedBy(4.dp)
                    ) {
                        Text(
                            text = "局面 ${uiState.formattedEvalText}",
                            fontSize = 12.sp,
                            fontWeight = FontWeight.SemiBold,
                            fontFamily = FontFamily.Monospace,
                            color = XiangqiColors.BoardLine,
                            modifier = Modifier
                                .clip(RoundedCornerShape(50))
                                .background(XiangqiColors.ParchmentTint)
                                .border(1.dp, XiangqiColors.CardSelectedBorder.copy(alpha = 0.6f), RoundedCornerShape(50))
                                .padding(horizontal = 9.dp, vertical = 4.dp)
                        )
                        IconButton(onClick = onToggleSound, modifier = Modifier.size(30.dp)) {
                            Icon(
                                imageVector = if (profile.soundEnabled) Icons.AutoMirrored.Filled.VolumeUp else Icons.AutoMirrored.Filled.VolumeOff,
                                contentDescription = "音效",
                                tint = if (profile.soundEnabled) XiangqiColors.GoldAccent else XiangqiColors.InkTertiary,
                                modifier = Modifier.size(18.dp)
                            )
                        }
                    }
                }

                // 上方：AI 对手信息卡
                val isAITurn = !uiState.status.isFinished && uiState.sideToMove == uiState.aiSide
                Box(modifier = Modifier.padding(horizontal = 14.dp)) {
                    PlayerStatusCard(
                        titlePrefix = "AI · ",
                        side = uiState.aiSide,
                        subtitle = "${uiState.difficulty.title} AI · ${uiState.aiStatusLine}",
                        subtitleHighlight = uiState.isAIThinking,
                        timerText = formatClock(uiState.aiElapsedSeconds),
                        isActive = isAITurn,
                        isLoading = uiState.isAIThinking,
                        isBot = true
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
                        playerSide = uiState.playerSide,
                        selectedPos = uiState.selectedPos,
                        legalTargets = uiState.legalTargets,
                        lastMove = uiState.lastMove,
                        hintMove = uiState.hintMove,
                        captureEffect = uiState.activeCaptureEffect,
                        isInteractive = uiState.isPlayersTurn,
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
                            Text(
                                text = "将军！",
                                fontSize = 26.sp,
                                fontWeight = FontWeight.Bold,
                                fontFamily = FontFamily.Serif,
                                color = Color.White
                            )
                        }
                    }
                }

                Column(
                    verticalArrangement = Arrangement.spacedBy(6.dp),
                    modifier = Modifier
                        .fillMaxWidth()
                        .padding(horizontal = 12.dp)
                ) {
                    // 下方：玩家信息卡
                    val isPlayerTurn = !uiState.status.isFinished && uiState.sideToMove == uiState.playerSide
                    PlayerStatusCard(
                        titlePrefix = "${profile.displayNickname} · ",
                        side = uiState.playerSide,
                        subtitle = "我方执${uiState.playerSide.shortName} · Elo ${profile.currentElo}",
                        subtitleHighlight = false,
                        timerText = formatClock(uiState.playerElapsedSeconds),
                        isActive = isPlayerTurn,
                        isLoading = false,
                        isBot = false
                    )

                    // 轮次提示与轻量僵持求和提示
                    Row(
                        verticalAlignment = Alignment.CenterVertically,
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
                                .padding(horizontal = 14.dp, vertical = 5.dp)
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

                    if (uiState.showStalemateDrawHint) {
                        Row(
                            verticalAlignment = Alignment.CenterVertically,
                            horizontalArrangement = Arrangement.Center,
                            modifier = Modifier
                                .fillMaxWidth()
                                .clip(RoundedCornerShape(50))
                                .background(XiangqiColors.CardSelectedFill)
                                .border(1.dp, XiangqiColors.CardSelectedBorder.copy(alpha = 0.7f), RoundedCornerShape(50))
                                .clickable(enabled = uiState.canOfferDraw) { controller.offerDraw() }
                                .padding(horizontal = 12.dp, vertical = 5.dp)
                        ) {
                            Text(
                                text = "已连续多步无吃子，点击可求和或继续对弈",
                                fontSize = 11.5.sp,
                                fontWeight = FontWeight.Medium,
                                color = XiangqiColors.BoardLine
                            )
                        }
                    }

                    // 轻量局面评估条
                    val fraction = (0.5f + (uiState.evaluationScore.toFloat().coerceIn(-10f, 10f) / 20f)).coerceIn(0.05f, 0.95f)
                    Row(
                        verticalAlignment = Alignment.CenterVertically,
                        horizontalArrangement = Arrangement.spacedBy(10.dp),
                        modifier = Modifier.fillMaxWidth()
                    ) {
                        Box(
                            modifier = Modifier
                                .weight(1f)
                                .height(9.dp)
                                .clip(RoundedCornerShape(50))
                                .background(XiangqiColors.ParchmentTint)
                                .border(0.8.dp, XiangqiColors.CardBorder, RoundedCornerShape(50))
                        ) {
                            Box(
                                modifier = Modifier
                                    .fillMaxWidth(fraction)
                                    .fillMaxHeight()
                                    .clip(RoundedCornerShape(50))
                                    .background(
                                        Brush.horizontalGradient(
                                            listOf(XiangqiColors.GoldAccent.copy(alpha = 0.65f), XiangqiColors.Vermilion.copy(alpha = 0.72f))
                                        )
                                    )
                            )
                        }
                        Text(
                            text = uiState.formattedEvalText,
                            fontSize = 12.5.sp,
                            fontWeight = FontWeight.SemiBold,
                            fontFamily = FontFamily.Monospace,
                            color = if (uiState.evaluationScore >= 0) XiangqiColors.Vermilion else XiangqiColors.InkPrimary
                        )
                    }

                    // 底部五键工具栏：悔棋 / 提示 / 求和 / 新局 / 认输
                    Row(
                        horizontalArrangement = Arrangement.spacedBy(6.dp),
                        modifier = Modifier.fillMaxWidth()
                    ) {
                        GameToolButton("悔棋", Icons.AutoMirrored.Filled.Undo, uiState.canUndo, { controller.undoMove() }, Modifier.weight(1f))
                        GameToolButton(if (uiState.isHintComputing) "计算" else "提示", Icons.Filled.Lightbulb, uiState.canRequestHint, { controller.requestHint() }, Modifier.weight(1f))
                        GameToolButton("求和", Icons.Filled.Handshake, uiState.canOfferDraw, { controller.offerDraw() }, Modifier.weight(1f))
                        GameToolButton("新局", Icons.Filled.Refresh, true, {
                            if (uiState.hasPlayerMadeMove && !uiState.status.isFinished) {
                                showNewGameConfirm = true
                            } else {
                                controller.startNewGame(uiState.difficulty, uiState.playerSide)
                            }
                        }, Modifier.weight(1f))
                        GameToolButton("认输", Icons.Filled.Flag, !uiState.status.isFinished, { showResignConfirm = true }, Modifier.weight(1f))
                    }
                }
            }
        }

        // 顶部轻量 Toast（如「AI 拒绝求和」）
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

        // 屏幕正中央醒目「绝杀」印章动效（停留 3 秒后自动弹出结算浮层）
        CheckmateSealBanner(
            visible = uiState.showCheckmateBanner,
            subtitle = uiState.checkmateSubtitle,
            modifier = Modifier.align(Alignment.Center)
        )

        // 终局结算浮层（右上角 × 关闭后保留终局棋盘供复盘）
        val record = uiState.settlementRecord
        if (uiState.showSettlementModal && record != null) {
            AIGameOverOverlay(
                record = record,
                onPlayAgain = { controller.startNewGame(uiState.difficulty, uiState.playerSide) },
                onOpenStats = {
                    controller.dismissSettlement()
                    onOpenStats()
                },
                onBackHome = {
                    controller.stop()
                    onBackHome()
                },
                onClose = { controller.dismissSettlement() }
            )
        }
    }

    if (showNewGameConfirm) {
        AlertDialog(
            onDismissRequest = { showNewGameConfirm = false },
            containerColor = XiangqiColors.CardBg,
            title = { Text("重新开始对局？", color = XiangqiColors.InkPrimary, fontWeight = FontWeight.Bold) },
            text = { Text("当前尚未分出胜负，重新开局不会扣除 Elo 积分。", color = XiangqiColors.InkSecondary) },
            confirmButton = {
                TextButton(onClick = {
                    showNewGameConfirm = false
                    controller.startNewGame(uiState.difficulty, uiState.playerSide)
                }) {
                    Text("重新开局", color = XiangqiColors.Vermilion, fontWeight = FontWeight.Bold)
                }
            },
            dismissButton = {
                TextButton(onClick = { showNewGameConfirm = false }) {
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
            text = { Text("认输将按本局难度（${uiState.difficulty.title}）结算 Elo 积分（${uiState.difficulty.lossEloDelta}）。", color = XiangqiColors.InkSecondary) },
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
internal fun PlayerStatusCard(
    titlePrefix: String,
    side: PieceColor,
    subtitle: String,
    subtitleHighlight: Boolean,
    timerText: String,
    isActive: Boolean,
    isLoading: Boolean,
    isBot: Boolean,
    stepTimerText: String? = null,
    timerUrgent: Boolean = false,
    stepTimerUrgent: Boolean = false
) {
    Row(
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(10.dp),
        modifier = Modifier
            .fillMaxWidth()
            .clip(RoundedCornerShape(13.dp))
            .background(XiangqiColors.CardBg)
            .border(
                width = if (isActive) 1.5.dp else 1.dp,
                color = if (isActive) XiangqiColors.CardSelectedBorder else XiangqiColors.CardBorder,
                shape = RoundedCornerShape(13.dp)
            )
            .padding(horizontal = 14.dp, vertical = 9.dp)
    ) {
        Box(
            contentAlignment = Alignment.Center,
            modifier = Modifier
                .size(36.dp)
                .clip(CircleShape)
                .background(XiangqiColors.ParchmentTint)
                .border(1.dp, if (isActive) XiangqiColors.CardSelectedBorder else XiangqiColors.CardBorder, CircleShape)
        ) {
            if (isLoading) {
                CircularProgressIndicator(
                    strokeWidth = 2.dp,
                    color = XiangqiColors.Vermilion,
                    modifier = Modifier.size(18.dp)
                )
            } else {
                Icon(
                    imageVector = if (isBot) Icons.Filled.Memory else Icons.Filled.Person,
                    contentDescription = null,
                    tint = if (side == PieceColor.RED) XiangqiColors.Vermilion else XiangqiColors.BoardLine,
                    modifier = Modifier.size(19.dp)
                )
            }
        }
        Column(modifier = Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(2.dp)) {
            Row {
                Text(titlePrefix, fontSize = 15.sp, fontWeight = FontWeight.Bold, color = XiangqiColors.InkPrimary)
                Text(
                    text = side.displayName,
                    fontSize = 15.sp,
                    fontWeight = FontWeight.Bold,
                    color = if (side == PieceColor.RED) XiangqiColors.Vermilion else XiangqiColors.BlackPieceText
                )
            }
            Text(
                text = subtitle,
                fontSize = 11.5.sp,
                color = if (subtitleHighlight) XiangqiColors.Vermilion else XiangqiColors.InkSecondary
            )
        }
        Column(horizontalAlignment = Alignment.End, verticalArrangement = Arrangement.spacedBy(2.dp)) {
            Text(
                text = timerText,
                fontSize = 16.sp,
                fontWeight = FontWeight.Bold,
                fontFamily = FontFamily.Monospace,
                color = if (timerUrgent) XiangqiColors.Vermilion else XiangqiColors.InkPrimary
            )
            if (!stepTimerText.isNullOrEmpty()) {
                Text(
                    text = stepTimerText,
                    fontSize = 11.sp,
                    fontWeight = FontWeight.SemiBold,
                    fontFamily = FontFamily.Monospace,
                    color = if (stepTimerUrgent) XiangqiColors.Vermilion else XiangqiColors.BoardLine,
                    modifier = Modifier
                        .clip(RoundedCornerShape(50))
                        .background(if (stepTimerUrgent) XiangqiColors.LossBadgeFill else XiangqiColors.ParchmentTint)
                        .padding(horizontal = 7.dp, vertical = 1.dp)
                )
            }
        }
    }
}

@Composable
internal fun GameToolButton(
    label: String,
    icon: ImageVector,
    enabled: Boolean,
    onClick: () -> Unit,
    modifier: Modifier = Modifier
) {
    Row(
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.Center,
        modifier = modifier
            .alpha(if (enabled) 1f else 0.55f)
            .clip(RoundedCornerShape(11.dp))
            .background(XiangqiColors.CardBg)
            .border(1.dp, XiangqiColors.CardBorder, RoundedCornerShape(11.dp))
            .clickable(enabled = enabled, onClick = onClick)
            .padding(vertical = 10.dp, horizontal = 3.dp)
    ) {
        Icon(icon, contentDescription = null, tint = XiangqiColors.InkPrimary, modifier = Modifier.size(14.dp))
        Spacer(Modifier.width(3.dp))
        Text(label, fontSize = 12.sp, fontWeight = FontWeight.Medium, color = XiangqiColors.InkPrimary, maxLines = 1)
    }
}

@Composable
private fun AIGameOverOverlay(
    record: MatchRecord,
    onPlayAgain: () -> Unit,
    onOpenStats: () -> Unit,
    onBackHome: () -> Unit,
    onClose: () -> Unit
) {
    val headline = when (record.result) {
        PlayerMatchResult.WIN -> "恭喜获胜"
        PlayerMatchResult.LOSS -> "惜败一局"
        PlayerMatchResult.DRAW -> "握手言和"
    }
    val accent = when (record.result) {
        PlayerMatchResult.WIN -> XiangqiColors.JadeGreen
        PlayerMatchResult.LOSS -> XiangqiColors.Vermilion
        PlayerMatchResult.DRAW -> XiangqiColors.GoldAccent
    }
    val deltaText = if (record.eloDelta >= 0) "+${record.eloDelta}" else "${record.eloDelta}"
    val rank = RankTier.forElo(record.eloAfter)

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
                        .size(62.dp)
                        .clip(CircleShape)
                        .background(accent.copy(alpha = 0.14f))
                ) {
                    Icon(Icons.Filled.EmojiEvents, contentDescription = null, tint = accent, modifier = Modifier.size(30.dp))
                }
                Text(headline, fontSize = 25.sp, fontWeight = FontWeight.Bold, fontFamily = FontFamily.Serif, color = XiangqiColors.InkPrimary)
                Text("${record.difficulty.aiDisplayName} · ${record.endReason.title}", fontSize = 13.5.sp, color = XiangqiColors.InkSecondary)

                Row(
                    modifier = Modifier
                        .fillMaxWidth()
                        .clip(RoundedCornerShape(12.dp))
                        .background(XiangqiColors.ParchmentTint)
                        .border(1.dp, XiangqiColors.CardBorder, RoundedCornerShape(12.dp))
                        .padding(vertical = 12.dp, horizontal = 8.dp),
                    horizontalArrangement = Arrangement.SpaceEvenly
                ) {
                    Column(horizontalAlignment = Alignment.CenterHorizontally) {
                        Text("本次积分", fontSize = 11.5.sp, color = XiangqiColors.InkSecondary)
                        Text(deltaText, fontSize = 22.sp, fontWeight = FontWeight.Bold, color = accent)
                    }
                    Column(horizontalAlignment = Alignment.CenterHorizontally) {
                        Text("当前 Elo", fontSize = 11.5.sp, color = XiangqiColors.InkSecondary)
                        Text("${record.eloAfter}", fontSize = 22.sp, fontWeight = FontWeight.Bold, color = XiangqiColors.InkPrimary)
                    }
                    Column(horizontalAlignment = Alignment.CenterHorizontally) {
                        Text("当前段位", fontSize = 11.5.sp, color = XiangqiColors.InkSecondary)
                        Text(rank.title, fontSize = 14.5.sp, fontWeight = FontWeight.SemiBold, color = XiangqiColors.Vermilion)
                    }
                }

                Text("共 ${record.totalRounds} 回合 · 用时 ${formatClock(record.durationSeconds)}", fontSize = 12.5.sp, color = XiangqiColors.InkTertiary)

                Button(
                    onClick = onPlayAgain,
                    shape = RoundedCornerShape(12.dp),
                    colors = ButtonDefaults.buttonColors(containerColor = XiangqiColors.Vermilion, contentColor = Color.White),
                    modifier = Modifier.fillMaxWidth().height(46.dp)
                ) {
                    Text("再来一局", fontSize = 16.sp, fontWeight = FontWeight.Bold)
                }

                Row(horizontalArrangement = Arrangement.spacedBy(10.dp), modifier = Modifier.fillMaxWidth()) {
                    Box(
                        contentAlignment = Alignment.Center,
                        modifier = Modifier
                            .weight(1f)
                            .clip(RoundedCornerShape(11.dp))
                            .background(XiangqiColors.CardBg)
                            .border(1.dp, XiangqiColors.CardBorder, RoundedCornerShape(11.dp))
                            .clickable(onClick = onOpenStats)
                            .padding(vertical = 11.dp)
                    ) {
                        Text("查看战绩", fontSize = 14.5.sp, fontWeight = FontWeight.Medium, color = XiangqiColors.InkPrimary)
                    }
                    Box(
                        contentAlignment = Alignment.Center,
                        modifier = Modifier
                            .weight(1f)
                            .clip(RoundedCornerShape(11.dp))
                            .background(XiangqiColors.CardBg)
                            .border(1.dp, XiangqiColors.CardBorder, RoundedCornerShape(11.dp))
                            .clickable(onClick = onBackHome)
                            .padding(vertical = 11.dp)
                    ) {
                        Text("返回首页", fontSize = 14.5.sp, fontWeight = FontWeight.Medium, color = XiangqiColors.InkSecondary)
                    }
                }
            }
            }
        }
    }
}
