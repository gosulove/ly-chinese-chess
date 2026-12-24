package com.leongyutrading.lychinesechess.ui.theme

import androidx.compose.animation.AnimatedVisibility
import androidx.compose.animation.core.Spring
import androidx.compose.animation.core.spring
import androidx.compose.animation.core.tween
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.scaleIn
import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxScope
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.KeyboardArrowLeft
import androidx.compose.material.icons.filled.Close
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.material3.lightColorScheme
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.leongyutrading.lychinesechess.core.service.OnlineConnectionState
import kotlin.math.cos
import kotlin.math.sin

object XiangqiColors {
    // 严格暖宣纸全浅色配色（禁止任何深色模式）
    val PaperBg = Color(0xFFFAF5EA)
    val PaperBgWarm = Color(0xFFF6EFE1)
    val CardBg = Color(0xFFFEFBF7)
    val CardSelectedFill = Color(0xFFFBF1DD)
    val CardBlushFill = Color(0xFFFDF3EF)
    val ParchmentTint = Color(0xFFF7EFDD)

    val CardBorder = Color(0xFFE2D4BE)
    val CardSelectedBorder = Color(0xFFC89B62)
    val BambooFrameLight = Color(0xFFE6C896)
    val BambooFrameDark = Color(0xFFCEA66E)
    val BambooBoardTop = Color(0xFFEBD2A4)
    val BambooBoardBottom = Color(0xFFDFC08C)
    val BoardLine = Color(0xFF6F4C2B)
    val BoardOuterGroove = Color(0xFF8B6036)

    val Vermilion = Color(0xFFB53425)
    val VermilionBright = Color(0xFFC8402C)
    val VermilionDark = Color(0xFF9B271B)
    val RedPieceText = Color(0xFFB2261D)
    val BlackPieceText = Color(0xFF201D1A)
    val PieceWoodLight = Color(0xFFF9EDD3)
    val PieceWoodMid = Color(0xFFF2DFBA)
    val PieceWoodDark = Color(0xFFE4C899)
    val PieceRim = Color(0xFFA88050)

    val InkPrimary = Color(0xFF28221C)
    val InkSecondary = Color(0xFF716354)
    val InkTertiary = Color(0xFF918372)
    val GoldAccent = Color(0xFFD49A3E)
    val GoldHighlight = Color(0xFFEAAF41)
    val JadeGreen = Color(0xFF328A5E)
    val JadeBadgeFill = Color(0xFFDFF2E6)
    val LossBadgeFill = Color(0xFFF7E3E0)
    val DrawBadgeFill = Color(0xFFEEE8DD)

    const val FOOTER_SIGNATURE = "Thanks for playing · By 冬天梁"
}

private val LightXiangqiScheme = lightColorScheme(
    primary = XiangqiColors.Vermilion,
    onPrimary = Color.White,
    secondary = XiangqiColors.CardSelectedBorder,
    background = XiangqiColors.PaperBg,
    surface = XiangqiColors.CardBg,
    onBackground = XiangqiColors.InkPrimary,
    onSurface = XiangqiColors.InkPrimary
)

@Composable
fun LYChineseChessTheme(content: @Composable () -> Unit) {
    MaterialTheme(
        colorScheme = LightXiangqiScheme,
        content = content
    )
}

@Composable
fun RicePaperBackground(
    showBambooAccents: Boolean = true,
    modifier: Modifier = Modifier,
    content: @Composable BoxScope.() -> Unit
) {
    Box(
        modifier = modifier
            .fillMaxSize()
            .background(
                Brush.linearGradient(
                    colors = listOf(XiangqiColors.PaperBg, XiangqiColors.PaperBgWarm)
                )
            )
    ) {
        // 极淡暖宣纸横向纤维质感与水墨竹影点缀
        Canvas(modifier = Modifier.fillMaxSize()) {
            val stepPx = 28.dp.toPx()
            var y = 0f
            while (y < size.height) {
                drawRect(
                    color = Color(0xFFC7B28F).copy(alpha = 0.04f),
                    topLeft = Offset(0f, y),
                    size = Size(size.width, 1.5f)
                )
                y += stepPx
            }

            if (showBambooAccents) {
                drawInkBamboo(
                    originX = size.width * 0.88f,
                    originY = size.height * 0.28f,
                    scale = 1.0f,
                    mirrorX = false
                )
                drawInkBamboo(
                    originX = size.width * 0.14f,
                    originY = size.height * 0.96f,
                    scale = 0.85f,
                    mirrorX = true
                )
            }
        }
        content()
    }
}

private fun androidx.compose.ui.graphics.drawscope.DrawScope.drawInkBamboo(
    originX: Float,
    originY: Float,
    scale: Float,
    mirrorX: Boolean
) {
    val ink = Color(0xFF403D36)
    val dir = if (mirrorX) -1f else 1f
    val stalkHeight = 220.dp.toPx() * scale

    // 主竹竿
    val stalk = Path().apply {
        moveTo(originX, originY)
        quadraticTo(
            originX - dir * 18.dp.toPx() * scale,
            originY - stalkHeight * 0.5f,
            originX - dir * 32.dp.toPx() * scale,
            originY - stalkHeight
        )
    }
    drawPath(stalk, color = ink.copy(alpha = 0.08f), style = Stroke(width = 5.dp.toPx() * scale, cap = StrokeCap.Round))

    fun leaf(cx: Float, cy: Float, lenDp: Float, angleDeg: Float, alpha: Float) {
        val len = lenDp.dp.toPx() * scale
        val rad = Math.toRadians(angleDeg.toDouble())
        val tipX = cx + dir * (cos(rad) * len).toFloat()
        val tipY = cy + (sin(rad) * len).toFloat()
        val perpX = -sin(rad).toFloat() * 8.dp.toPx() * scale * dir
        val perpY = cos(rad).toFloat() * 8.dp.toPx() * scale
        val midX = (cx + tipX) * 0.5f
        val midY = (cy + tipY) * 0.5f
        val p = Path().apply {
            moveTo(cx, cy)
            quadraticTo(midX + perpX, midY + perpY, tipX, tipY)
            quadraticTo(midX - perpX * 0.65f, midY - perpY * 0.65f, cx, cy)
            close()
        }
        drawPath(p, color = ink.copy(alpha = alpha))
    }

    val c1x = originX - dir * 18.dp.toPx() * scale
    val c1y = originY - stalkHeight * 0.65f
    leaf(c1x, c1y, 64f, 150f, 0.095f)
    leaf(c1x, c1y, 54f, 122f, 0.075f)
    leaf(c1x, c1y, 58f, 174f, 0.07f)
    leaf(c1x, c1y, 44f, 96f, 0.06f)

    val c2x = originX - dir * 10.dp.toPx() * scale
    val c2y = originY - stalkHeight * 0.38f
    leaf(c2x, c2y, 58f, 144f, 0.08f)
    leaf(c2x, c2y, 48f, 168f, 0.065f)
}

@Composable
fun XiangqiRedSeal() {
    Column(
        horizontalAlignment = Alignment.CenterHorizontally,
        modifier = Modifier
            .clip(RoundedCornerShape(4.dp))
            .background(XiangqiColors.Vermilion.copy(alpha = 0.07f))
            .border(1.2.dp, XiangqiColors.Vermilion.copy(alpha = 0.85f), RoundedCornerShape(4.dp))
            .padding(horizontal = 4.dp, vertical = 2.dp)
    ) {
        Text("象", fontSize = 10.sp, lineHeight = 11.sp, fontWeight = FontWeight.Bold, fontFamily = FontFamily.Serif, color = XiangqiColors.Vermilion)
        Text("棋", fontSize = 10.sp, lineHeight = 11.sp, fontWeight = FontWeight.Bold, fontFamily = FontFamily.Serif, color = XiangqiColors.Vermilion)
    }
}

@Composable
fun MiniPieceToken(
    character: String,
    isRed: Boolean,
    size: Dp = 26.dp,
    dimmed: Boolean = false
) {
    val glyphColor = if (isRed) XiangqiColors.RedPieceText else XiangqiColors.BlackPieceText
    Box(
        contentAlignment = Alignment.Center,
        modifier = Modifier
            .size(size)
            .shadow(if (dimmed) 0.dp else 2.dp, CircleShape)
            .clip(CircleShape)
            .background(
                Brush.linearGradient(
                    colors = listOf(XiangqiColors.PieceWoodLight, XiangqiColors.PieceWoodDark)
                )
            )
            .border(1.dp, XiangqiColors.PieceRim.copy(alpha = if (dimmed) 0.35f else 0.85f), CircleShape)
            .padding(2.5.dp)
            .border(0.7.dp, glyphColor.copy(alpha = if (dimmed) 0.16f else 0.38f), CircleShape)
    ) {
        Text(
            text = character,
            fontSize = (size.value * 0.50f).sp,
            fontWeight = FontWeight.Bold,
            fontFamily = FontFamily.Serif,
            color = glyphColor.copy(alpha = if (dimmed) 0.38f else 1f)
        )
    }
}

@Composable
fun CircleBackButton(onClick: () -> Unit) {
    Surface(
        onClick = onClick,
        shape = CircleShape,
        color = XiangqiColors.CardBg,
        border = BorderStroke(1.dp, XiangqiColors.CardBorder),
        shadowElevation = 2.dp,
        modifier = Modifier.size(36.dp)
    ) {
        Box(contentAlignment = Alignment.Center) {
            Icon(
                imageVector = Icons.AutoMirrored.Filled.KeyboardArrowLeft,
                contentDescription = "返回",
                tint = XiangqiColors.InkSecondary,
                modifier = Modifier.size(22.dp)
            )
        }
    }
}

@Composable
fun ConnectionStatusBadge(
    state: OnlineConnectionState,
    connectedLabel: String = "已连接",
    onClick: (() -> Unit)? = null
) {
    val (dotColor, fillColor, text) = when (state) {
        OnlineConnectionState.CONNECTED -> Triple(XiangqiColors.JadeGreen, XiangqiColors.JadeBadgeFill, connectedLabel)
        OnlineConnectionState.CONNECTING -> Triple(XiangqiColors.GoldAccent, XiangqiColors.ParchmentTint, "连接中")
        OnlineConnectionState.DISCONNECTED -> Triple(XiangqiColors.Vermilion, XiangqiColors.LossBadgeFill, "未连接")
    }

    Row(
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(5.dp),
        modifier = Modifier
            .clip(RoundedCornerShape(50))
            .background(fillColor)
            .border(1.dp, dotColor.copy(alpha = 0.32f), RoundedCornerShape(50))
            .let { if (onClick != null) it.clickable(onClick = onClick) else it }
            .padding(horizontal = 10.dp, vertical = 5.dp)
    ) {
        Box(
            modifier = Modifier
                .size(7.dp)
                .clip(CircleShape)
                .background(dotColor)
        )
        Text(
            text = text,
            fontSize = 12.sp,
            fontWeight = FontWeight.SemiBold,
            color = dotColor
        )
    }
}

@Composable
fun ChineseFramedCard(
    modifier: Modifier = Modifier,
    fillColor: Color = XiangqiColors.CardBg,
    borderColor: Color = XiangqiColors.CardSelectedBorder,
    cornerRadius: Dp = 18.dp,
    onClick: (() -> Unit)? = null,
    content: @Composable BoxScope.() -> Unit
) {
    val shape = RoundedCornerShape(cornerRadius)
    val innerShape = RoundedCornerShape((cornerRadius - 4.dp).coerceAtLeast(8.dp))
    Box(
        modifier = modifier
            .shadow(4.dp, shape, ambientColor = Color(0xFF6B4C2B), spotColor = Color(0xFF6B4C2B))
            .clip(shape)
            .background(fillColor)
            .border(1.5.dp, borderColor, shape)
            .let { if (onClick != null) it.clickable(onClick = onClick) else it }
    ) {
        Box(
            modifier = Modifier
                .matchParentSize()
                .padding(5.dp)
                .border(0.9.dp, borderColor.copy(alpha = 0.32f), innerShape)
        )
        content()
    }
}

@Composable
fun SignatureFooter(modifier: Modifier = Modifier) {
    Text(
        text = XiangqiColors.FOOTER_SIGNATURE,
        fontSize = 12.sp,
        color = XiangqiColors.InkTertiary,
        textAlign = TextAlign.Center,
        modifier = modifier
            .fillMaxWidth()
            .padding(vertical = 7.dp)
    )
}

@Composable
fun ModalCloseButton(
    onClick: () -> Unit,
    modifier: Modifier = Modifier
) {
    Surface(
        onClick = onClick,
        shape = CircleShape,
        color = XiangqiColors.ParchmentTint,
        border = BorderStroke(1.dp, XiangqiColors.CardBorder),
        shadowElevation = 2.dp,
        modifier = modifier.size(30.dp)
    ) {
        Box(contentAlignment = Alignment.Center) {
            Icon(
                imageVector = Icons.Filled.Close,
                contentDescription = "关闭弹窗查看棋盘",
                tint = XiangqiColors.InkSecondary,
                modifier = Modifier.size(16.dp)
            )
        }
    }
}

@Composable
fun CheckmateSealBanner(
    visible: Boolean,
    subtitle: String,
    modifier: Modifier = Modifier
) {
    AnimatedVisibility(
        visible = visible,
        enter = scaleIn(
            initialScale = 0.72f,
            animationSpec = spring(
                dampingRatio = Spring.DampingRatioMediumBouncy,
                stiffness = Spring.StiffnessMediumLow
            )
        ) + fadeIn(animationSpec = tween(220)),
        exit = fadeOut(animationSpec = tween(260)),
        modifier = modifier
    ) {
        Box(
            modifier = Modifier
                .shadow(14.dp, RoundedCornerShape(24.dp))
                .clip(RoundedCornerShape(24.dp))
                .background(XiangqiColors.PaperBg.copy(alpha = 0.94f))
                .border(1.5.dp, XiangqiColors.CardSelectedBorder, RoundedCornerShape(24.dp))
                .padding(8.dp)
        ) {
            Box(
                contentAlignment = Alignment.Center,
                modifier = Modifier
                    .clip(RoundedCornerShape(18.dp))
                    .background(
                        Brush.linearGradient(
                            colors = listOf(XiangqiColors.VermilionBright, XiangqiColors.VermilionDark)
                        )
                    )
                    .border(2.5.dp, XiangqiColors.PieceWoodLight, RoundedCornerShape(18.dp))
                    .padding(5.dp)
                    .border(1.1.dp, XiangqiColors.PieceWoodLight.copy(alpha = 0.72f), RoundedCornerShape(13.dp))
                    .padding(horizontal = 36.dp, vertical = 18.dp)
            ) {
                Column(
                    horizontalAlignment = Alignment.CenterHorizontally,
                    verticalArrangement = Arrangement.spacedBy(4.dp)
                ) {
                    Text(
                        text = "绝 杀",
                        fontSize = 44.sp,
                        fontWeight = FontWeight.Bold,
                        fontFamily = FontFamily.Serif,
                        letterSpacing = 4.sp,
                        color = XiangqiColors.PieceWoodLight
                    )
                    if (subtitle.isNotEmpty()) {
                        Text(
                            text = subtitle,
                            fontSize = 13.sp,
                            fontWeight = FontWeight.SemiBold,
                            letterSpacing = 1.sp,
                            color = XiangqiColors.PieceWoodLight.copy(alpha = 0.92f)
                        )
                    }
                }
            }
        }
    }
}
