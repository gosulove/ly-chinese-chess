package com.leongyutrading.lychinesechess.ui.components

import android.content.res.Resources
import android.graphics.BitmapFactory
import android.graphics.Paint
import android.graphics.Typeface
import androidx.compose.animation.core.Animatable
import androidx.compose.animation.core.LinearEasing
import androidx.compose.animation.core.tween
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.gestures.awaitEachGesture
import androidx.compose.foundation.gestures.awaitFirstDown
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.aspectRatio
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Rect
import androidx.compose.ui.geometry.RoundRect
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.FilterQuality
import androidx.compose.ui.graphics.ImageBitmap
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.PathEffect
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.StrokeJoin
import androidx.compose.ui.graphics.asImageBitmap
import androidx.compose.ui.graphics.drawscope.DrawScope
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.drawscope.clipPath
import androidx.compose.ui.graphics.drawscope.drawIntoCanvas
import androidx.compose.ui.graphics.drawscope.rotate
import androidx.compose.ui.graphics.drawscope.translate
import androidx.compose.ui.graphics.nativeCanvas
import androidx.compose.ui.graphics.toArgb
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.unit.IntOffset
import androidx.compose.ui.unit.IntSize
import androidx.compose.ui.unit.dp
import com.leongyutrading.lychinesechess.R
import com.leongyutrading.lychinesechess.core.model.BoardPos
import com.leongyutrading.lychinesechess.core.model.CaptureEffectEvent
import com.leongyutrading.lychinesechess.core.model.ChessMove
import com.leongyutrading.lychinesechess.core.model.Piece
import com.leongyutrading.lychinesechess.core.model.PieceColor
import com.leongyutrading.lychinesechess.ui.theme.XiangqiColors
import kotlin.math.PI
import kotlin.math.cos
import kotlin.math.hypot
import kotlin.math.pow
import kotlin.math.roundToInt
import kotlin.math.sin

private class ChessAssetBitmaps(
    val board: ImageBitmap,
    val pieces: Map<String, ImageBitmap>
)

private fun decodeAssetBitmap(resources: Resources, resId: Int): ImageBitmap {
    val opts = BitmapFactory.Options().apply { inScaled = false }
    return BitmapFactory.decodeResource(resources, resId, opts).asImageBitmap()
}

private fun loadChessAssets(resources: Resources): ChessAssetBitmaps {
    val pieceIds = mapOf(
        "piece_red_shuai" to R.drawable.piece_red_shuai,
        "piece_red_shi" to R.drawable.piece_red_shi,
        "piece_red_xiang" to R.drawable.piece_red_xiang,
        "piece_red_che" to R.drawable.piece_red_che,
        "piece_red_ma" to R.drawable.piece_red_ma,
        "piece_red_pao" to R.drawable.piece_red_pao,
        "piece_red_bing" to R.drawable.piece_red_bing,
        "piece_black_jiang" to R.drawable.piece_black_jiang,
        "piece_black_shi" to R.drawable.piece_black_shi,
        "piece_black_xiang" to R.drawable.piece_black_xiang,
        "piece_black_che" to R.drawable.piece_black_che,
        "piece_black_ma" to R.drawable.piece_black_ma,
        "piece_black_pao" to R.drawable.piece_black_pao,
        "piece_black_zu" to R.drawable.piece_black_zu
    )
    return ChessAssetBitmaps(
        board = decodeAssetBitmap(resources, R.drawable.board_bamboo),
        pieces = pieceIds.mapValues { (_, id) -> decodeAssetBitmap(resources, id) }
    )
}

/**
 * 9×10 放大版雕花竹木中国象棋交互棋盘
 * 使用导入的高清雕花竹木底图（board_bamboo）与 14 枚 2.5D 实木棋子切图，
 * 保留选子金色高亮环、柔和底部投影、0.32s 利落吃子动效与防误触拖拽走子
 */
@Composable
fun XiangqiBoardCanvas(
    squares: List<Piece?>,
    playerSide: PieceColor,
    selectedPos: BoardPos?,
    legalTargets: Set<BoardPos>,
    lastMove: ChessMove?,
    hintMove: ChessMove? = null,
    captureEffect: CaptureEffectEvent? = null,
    isInteractive: Boolean,
    onTap: (BoardPos) -> Unit,
    onSelect: (BoardPos) -> Unit,
    onDragMove: (BoardPos, BoardPos) -> Unit,
    modifier: Modifier = Modifier
) {
    val context = LocalContext.current
    val assets = remember(context) { loadChessAssets(context.resources) }

    val latestSquares by rememberUpdatedState(squares)
    val latestSide by rememberUpdatedState(playerSide)
    val latestSelected by rememberUpdatedState(selectedPos)
    val latestTargets by rememberUpdatedState(legalTargets)
    val latestInteractive by rememberUpdatedState(isInteractive)
    val latestOnTap by rememberUpdatedState(onTap)
    val latestOnSelect by rememberUpdatedState(onSelect)
    val latestOnDragMove by rememberUpdatedState(onDragMove)

    var activeDragPos by remember { mutableStateOf<BoardPos?>(null) }
    var dragCurrentPt by remember { mutableStateOf(Offset.Zero) }
    var dragHoverTarget by remember { mutableStateOf<BoardPos?>(null) }

    // 0.52s 强化吃子动效进度（0 -> 1 线性推进，内部按精确毫秒阶段编排）
    val captureProgress = remember { Animatable(1f) }
    LaunchedEffect(captureEffect?.id) {
        if (captureEffect != null) {
            captureProgress.snapTo(0f)
            captureProgress.animateTo(
                targetValue = 1f,
                animationSpec = tween(durationMillis = 520, easing = LinearEasing)
            )
        } else {
            captureProgress.snapTo(1f)
        }
    }

    val captureGlyphPaint = remember {
        Paint(Paint.ANTI_ALIAS_FLAG).apply {
            textAlign = Paint.Align.CENTER
            typeface = Typeface.create(Typeface.SERIF, Typeface.BOLD)
            isFakeBoldText = true
        }
    }

    Box(
        modifier = modifier.aspectRatio(BoardGeom.BOARD_ASPECT_RATIO)
    ) {
        Canvas(
            modifier = Modifier
                .fillMaxSize()
                .pointerInput(Unit) {
                    val dragThresholdPx = 10.dp.toPx()
                    awaitEachGesture {
                        val down = awaitFirstDown(requireUnconsumed = false)
                        if (!latestInteractive) return@awaitEachGesture

                        val metrics = BoardGeom(size.width.toFloat(), size.height.toFloat())
                        val flipped = latestSide == PieceColor.BLACK
                        val startPos = metrics.nearestPos(down.position, flipped, 0.49f)
                        var draggingFrom: BoardPos? = null
                        var lastPt = down.position

                        while (true) {
                            val event = awaitPointerEvent()
                            val change = event.changes.firstOrNull() ?: break
                            lastPt = change.position

                            if (!change.pressed) {
                                if (draggingFrom != null) {
                                    val aim = Offset(lastPt.x, lastPt.y - metrics.cellSize * 0.18f)
                                    val drop = dragHoverTarget ?: metrics.nearestPos(aim, flipped, 0.56f)
                                    if (drop != null && latestTargets.contains(drop)) {
                                        latestOnDragMove(draggingFrom, drop)
                                    }
                                } else {
                                    val tapped = metrics.nearestPos(lastPt, flipped, 0.49f)
                                    if (tapped != null) {
                                        latestOnTap(tapped)
                                    }
                                }
                                activeDragPos = null
                                dragHoverTarget = null
                                break
                            }

                            val dist = hypot(lastPt.x - down.position.x, lastPt.y - down.position.y)
                            if (draggingFrom == null && dist > dragThresholdPx && startPos != null) {
                                val p = latestSquares.getOrNull(startPos.index)
                                if (p != null && p.color == latestSide) {
                                    draggingFrom = startPos
                                    activeDragPos = startPos
                                    if (latestSelected != startPos) {
                                        latestOnSelect(startPos)
                                    }
                                }
                            }

                            if (draggingFrom != null) {
                                dragCurrentPt = lastPt
                                val aim = Offset(lastPt.x, lastPt.y - metrics.cellSize * 0.18f)
                                val hovered = metrics.nearestPos(aim, flipped, 0.56f)
                                dragHoverTarget = if (hovered != null && latestTargets.contains(hovered)) hovered else null
                            }
                        }
                    }
                }
        ) {
            val metrics = BoardGeom(size.width, size.height)
            val flipped = playerSide == PieceColor.BLACK
            val hasActiveCapture = captureEffect != null && captureProgress.value < 0.998f
            val captureSec = if (hasActiveCapture) captureProgress.value * 0.52f else 0.52f

            // 0.09s 撞击瞬间棋盘微震（±2.2dp）
            var shakeX = 0f
            var shakeY = 0f
            if (hasActiveCapture && captureSec >= 0.14f && captureSec < 0.23f) {
                val u = (captureSec - 0.14f) / 0.09f
                val amp = 2.2.dp.toPx() * (1f - u)
                shakeX = amp * sin(u * 28f)
                shakeY = amp * cos(u * 34f)
            }

            translate(left = shakeX, top = shakeY) {
                // 1. 雕花竹木棋盘底图（board_bamboo）
                drawBambooBoardImage(metrics, assets.board)

                // 2. 上一手起止标记框
                if (lastMove != null) {
                    drawCornerBrackets(metrics.point(lastMove.from, flipped), metrics.pieceRadius * 1.96f, XiangqiColors.GoldAccent)
                    drawCornerBrackets(metrics.point(lastMove.to, flipped), metrics.pieceRadius * 1.96f, XiangqiColors.Vermilion.copy(alpha = 0.88f))
                }

                // 3. 提示走法高亮（仅人机模式）
                if (hintMove != null) {
                    val pFrom = metrics.point(hintMove.from, flipped)
                    val pTo = metrics.point(hintMove.to, flipped)
                    drawLine(
                        color = XiangqiColors.JadeGreen.copy(alpha = 0.78f),
                        start = pFrom,
                        end = pTo,
                        strokeWidth = 2.6.dp.toPx(),
                        cap = StrokeCap.Round,
                        pathEffect = PathEffect.dashPathEffect(floatArrayOf(12f, 10f), 0f)
                    )
                    drawCircle(
                        color = XiangqiColors.JadeGreen,
                        radius = metrics.pieceRadius * 1.08f,
                        center = pFrom,
                        style = Stroke(width = 2.6.dp.toPx())
                    )
                    drawCircle(
                        color = XiangqiColors.JadeGreen.copy(alpha = 0.24f),
                        radius = metrics.pieceRadius * 0.72f,
                        center = pTo
                    )
                    drawCircle(
                        color = XiangqiColors.JadeGreen,
                        radius = metrics.pieceRadius * 0.72f,
                        center = pTo,
                        style = Stroke(width = 2.4.dp.toPx())
                    )
                }

                // 4. 高清 2.5D 实木棋子切图层
                for (idx in squares.indices) {
                    val piece = squares[idx] ?: continue
                    val pos = BoardPos.fromIndex(idx)
                    if (hasActiveCapture && captureEffect?.position == pos && captureSec < 0.255f) {
                        continue
                    }
                    val isDraggingThis = activeDragPos == pos
                    val isSelected = selectedPos == pos && !isDraggingThis
                    val pt = metrics.point(pos, flipped)

                    drawWoodPieceBitmap(
                        bitmap = assets.pieces[piece.drawableName],
                        center = pt,
                        radius = metrics.pieceRadius * (if (isSelected) 1.06f else 1.0f),
                        isSelected = isSelected,
                        isLifted = false,
                        alpha = if (isDraggingThis) 0.25f else 1.0f
                    )
                }

                // 5. 合法落点提示（空位半透明圆点 + 可吃子高亮环）
                for (target in legalTargets) {
                    val pt = metrics.point(target, flipped)
                    val isCapture = squares.getOrNull(target.index) != null
                    val isHovered = dragHoverTarget == target
                    if (isCapture) {
                        val col = if (isHovered) XiangqiColors.Vermilion else XiangqiColors.GoldHighlight
                        drawCircle(color = col.copy(alpha = 0.16f), radius = metrics.pieceRadius * 1.06f, center = pt)
                        drawCircle(
                            color = col,
                            radius = metrics.pieceRadius * 1.06f,
                            center = pt,
                            style = Stroke(width = (if (isHovered) 3.4f else 2.6f).dp.toPx())
                        )
                    } else {
                        val dotRadius = metrics.pieceRadius * (if (isHovered) 0.40f else 0.30f)
                        drawCircle(
                            color = XiangqiColors.GoldAccent.copy(alpha = if (isHovered) 0.90f else 0.75f),
                            radius = dotRadius,
                            center = pt
                        )
                        drawCircle(
                            color = Color.White.copy(alpha = 0.68f),
                            radius = dotRadius,
                            center = pt,
                            style = Stroke(width = 1.dp.toPx())
                        )
                    }
                }

                // 6. 吃子 0.52s 强化动效层（攻方放大拍下回弹 + 被吃子弹开旋转 + 双层金色冲击波 + 12 碎光 + 放大「吃」字悬停）
                if (hasActiveCapture && captureEffect != null) {
                    drawCaptureEffect(
                        attackerBitmap = assets.pieces[captureEffect.attackerPiece.drawableName],
                        capturedBitmap = assets.pieces[captureEffect.capturedPiece.drawableName],
                        fromPt = metrics.point(captureEffect.fromPosition, flipped),
                        toPt = metrics.point(captureEffect.position, flipped),
                        cellSize = metrics.cellSize,
                        pieceRadius = metrics.pieceRadius,
                        elapsedSec = captureSec,
                        glyphPaint = captureGlyphPaint
                    )
                }

                // 7. 正在拖拽中的浮起 2.5D 棋子
                val dragPos = activeDragPos
                if (dragPos != null) {
                    val dragPiece = squares.getOrNull(dragPos.index)
                    if (dragPiece != null) {
                        val liftedCenter = Offset(dragCurrentPt.x, dragCurrentPt.y - metrics.cellSize * 0.32f)
                        drawWoodPieceBitmap(
                            bitmap = assets.pieces[dragPiece.drawableName],
                            center = liftedCenter,
                            radius = metrics.pieceRadius * 1.13f,
                            isSelected = true,
                            isLifted = true,
                            alpha = 1.0f
                        )
                    }
                }
            }
        }
    }
}

private class BoardGeom(canvasWidth: Float, canvasHeight: Float) {
    val boardWidth: Float
    val boardHeight: Float
    val originX: Float
    val originY: Float
    val gridLeft: Float
    val gridTop: Float
    val cellWidth: Float
    val cellHeight: Float
    val cellSize: Float
    val pieceRadius: Float

    init {
        val ratio = BOARD_ASPECT_RATIO
        val fittedW = minOf(canvasWidth, canvasHeight * ratio).coerceAtLeast(1f)
        val fittedH = fittedW / ratio
        boardWidth = fittedW
        boardHeight = fittedH
        originX = (canvasWidth - fittedW) * 0.5f
        originY = (canvasHeight - fittedH) * 0.5f

        val left = originX + fittedW * GRID_LEFT_FRAC
        val right = originX + fittedW * GRID_RIGHT_FRAC
        val top = originY + fittedH * GRID_TOP_FRAC
        val bottom = originY + fittedH * GRID_BOTTOM_FRAC

        gridLeft = left
        gridTop = top
        cellWidth = (right - left) / 8f
        cellHeight = (bottom - top) / 9f
        cellSize = minOf(cellWidth, cellHeight)
        pieceRadius = cellSize * 0.47f
    }

    fun xForDisplayCol(col: Int): Float = gridLeft + col * cellWidth

    fun yForDisplayRow(row: Int): Float = gridTop + row * cellHeight

    fun point(pos: BoardPos, flipped: Boolean): Offset {
        val col = if (flipped) 8 - pos.col else pos.col
        val row = if (flipped) 9 - pos.row else pos.row
        return Offset(xForDisplayCol(col), yForDisplayRow(row))
    }

    fun nearestPos(pt: Offset, flipped: Boolean, maxDistFactor: Float): BoardPos? {
        val col = ((pt.x - gridLeft) / cellWidth).roundToInt()
        val row = ((pt.y - gridTop) / cellHeight).roundToInt()
        if (col !in 0..8 || row !in 0..9) return null

        val dist = hypot(pt.x - xForDisplayCol(col), pt.y - yForDisplayRow(row))
        if (dist > cellSize * maxDistFactor) return null

        val actualCol = if (flipped) 8 - col else col
        val actualRow = if (flipped) 9 - row else row
        return BoardPos(row = actualRow, col = actualCol)
    }

    companion object {
        /** 新浅色雕花竹木底图 board_bamboo.png 精确宽高比（671 × 754） */
        const val BOARD_ASPECT_RATIO = 671f / 754f
        /** 底图 9×10 标准刻线区域的归一化四边内边距（相邻行与河界垂直间距完全相等） */
        const val GRID_LEFT_FRAC = 60f / 671f
        const val GRID_RIGHT_FRAC = 610f / 671f
        const val GRID_TOP_FRAC = 63f / 754f
        const val GRID_BOTTOM_FRAC = 688f / 754f
    }
}

private fun DrawScope.drawBambooBoardImage(metrics: BoardGeom, boardBitmap: ImageBitmap) {
    val cornerPx = 11.dp.toPx()
    val corner = CornerRadius(cornerPx, cornerPx)
    val boardTopLeft = Offset(metrics.originX, metrics.originY)
    val boardSize = Size(metrics.boardWidth, metrics.boardHeight)

    // 柔和棋盘底影
    drawRoundRect(
        color = Color(0xFF5C3D1A).copy(alpha = 0.22f),
        topLeft = Offset(boardTopLeft.x, boardTopLeft.y + 4.dp.toPx()),
        size = boardSize,
        cornerRadius = corner
    )

    val clipRect = Path().apply {
        addRoundRect(
            RoundRect(
                Rect(
                    boardTopLeft.x,
                    boardTopLeft.y,
                    boardTopLeft.x + boardSize.width,
                    boardTopLeft.y + boardSize.height
                ),
                corner
            )
        )
    }
    clipPath(clipRect) {
        drawImage(
            image = boardBitmap,
            dstOffset = IntOffset(boardTopLeft.x.roundToInt(), boardTopLeft.y.roundToInt()),
            dstSize = IntSize(boardSize.width.roundToInt().coerceAtLeast(1), boardSize.height.roundToInt().coerceAtLeast(1)),
            filterQuality = FilterQuality.High
        )
    }

    drawRoundRect(
        color = XiangqiColors.BoardOuterGroove.copy(alpha = 0.45f),
        topLeft = boardTopLeft,
        size = boardSize,
        cornerRadius = corner,
        style = Stroke(width = 1.dp.toPx())
    )
}

/**
 * 绘制高清 2.5D 实木棋子切图，保留选子金色发光外环与柔和底部投影
 */
private fun DrawScope.drawWoodPieceBitmap(
    bitmap: ImageBitmap?,
    center: Offset,
    radius: Float,
    isSelected: Boolean,
    isLifted: Boolean,
    alpha: Float
) {
    val liftY = when {
        isLifted -> -3.5.dp.toPx()
        isSelected -> -2.dp.toPx()
        else -> 0f
    }
    val drawCenter = Offset(center.x, center.y + liftY)

    // 1. 选中状态金色发光外环
    if (isSelected) {
        drawCircle(
            brush = Brush.radialGradient(
                colors = listOf(
                    XiangqiColors.GoldHighlight.copy(alpha = 0.46f * alpha),
                    XiangqiColors.GoldHighlight.copy(alpha = 0f)
                ),
                center = drawCenter,
                radius = radius * 1.32f
            ),
            radius = radius * 1.32f,
            center = drawCenter
        )
        drawCircle(
            color = XiangqiColors.GoldHighlight.copy(alpha = alpha),
            radius = radius * 1.08f,
            center = drawCenter,
            style = Stroke(width = 2.6.dp.toPx())
        )
    }

    // 2. 棋盘底部柔和投射阴影
    val shadowX = center.x + (if (isLifted) 2.5f else 1.2f).dp.toPx()
    val shadowY = center.y + (if (isLifted) 7.0f else if (isSelected) 4.8f else 2.8f).dp.toPx()
    val shadowW = radius * 2.08f
    val shadowH = radius * 1.80f
    drawOval(
        brush = Brush.radialGradient(
            colors = listOf(
                Color(0xFF38210A).copy(alpha = (if (isLifted) 0.38f else if (isSelected) 0.40f else 0.32f) * alpha),
                Color(0xFF38210A).copy(alpha = 0f)
            ),
            center = Offset(shadowX, shadowY),
            radius = radius * 1.08f
        ),
        topLeft = Offset(shadowX - shadowW * 0.5f, shadowY - shadowH * 0.5f),
        size = Size(shadowW, shadowH)
    )

    // 3. 高清 2.5D 实木棋子位图
    if (bitmap != null) {
        val diameterPx = (radius * 2f).roundToInt().coerceAtLeast(1)
        val left = (drawCenter.x - radius).roundToInt()
        val top = (drawCenter.y - radius).roundToInt()
        drawImage(
            image = bitmap,
            dstOffset = IntOffset(left, top),
            dstSize = IntSize(diameterPx, diameterPx),
            alpha = alpha,
            filterQuality = FilterQuality.High
        )
    }
}

/**
 * 0.52s 强化吃子动效：
 * 攻方 1.28x 抬高放大拍下回弹 + 被吃子斜上弹开旋转 32° 退场 + 双层金色冲击波 + 12 颗微光粒子 + 放大 40%「吃」字 1.45x->1.0x 悬停 0.25s 淡出
 */
private fun DrawScope.drawCaptureEffect(
    attackerBitmap: ImageBitmap?,
    capturedBitmap: ImageBitmap?,
    fromPt: Offset,
    toPt: Offset,
    cellSize: Float,
    pieceRadius: Float,
    elapsedSec: Float,
    glyphPaint: Paint
) {
    val t = elapsedSec.coerceIn(0f, 0.52f)
    val d = pieceRadius * 2f

    // 1. 冲击波与 12 颗微光粒子（t = 0.14s 撞击后扩散至 0.50s）
    if (t >= 0.14f) {
        val impactRaw = ((t - 0.14f) / 0.36f).coerceIn(0f, 1f)
        val impactEase = 1f - (1f - impactRaw).pow(2)
        val inv = 1f - impactRaw

        // 外层金色冲击波
        val outerR = pieceRadius * (0.55f + 1.80f * impactEase)
        drawCircle(
            color = XiangqiColors.GoldHighlight.copy(alpha = 0.95f * inv),
            radius = outerR,
            center = toPt,
            style = Stroke(width = (4.0f - 3.2f * impactRaw).dp.toPx())
        )

        // 内层错峰金色冲击波（t >= 0.18s）
        if (t >= 0.18f) {
            val innerRaw = ((t - 0.18f) / 0.30f).coerceIn(0f, 1f)
            val innerEase = 1f - (1f - innerRaw).pow(2)
            val innerR = pieceRadius * (0.48f + 1.30f * innerEase)
            drawCircle(
                color = XiangqiColors.GoldHighlight.copy(alpha = 0.85f * (1f - innerRaw)),
                radius = innerR,
                center = toPt,
                style = Stroke(width = (3.0f - 2.4f * innerRaw).dp.toPx())
            )
        }

        // 中心瞬时金色光晕
        val glowR = pieceRadius * (0.65f + 0.90f * impactEase)
        drawCircle(
            brush = Brush.radialGradient(
                colors = listOf(
                    XiangqiColors.GoldHighlight.copy(alpha = 0.48f * inv.pow(1.5f)),
                    XiangqiColors.GoldAccent.copy(alpha = 0f)
                ),
                center = toPt,
                radius = glowR
            ),
            radius = glowR,
            center = toPt
        )

        // 12 颗细碎金色微光粒子
        val angles = floatArrayOf(12f, 42f, 74f, 102f, 134f, 165f, 195f, 226f, 256f, 286f, 316f, 346f)
        for (i in angles.indices) {
            val rad = Math.toRadians(angles[i].toDouble())
            val maxDistFactor = when {
                i % 3 == 0 -> 1.18f
                i % 2 == 0 -> 0.98f
                else -> 0.84f
            }
            val dist = d * (0.26f + (maxDistFactor - 0.26f) * impactEase)
            val px = toPt.x + (cos(rad) * dist).toFloat()
            val py = toPt.y + (sin(rad) * dist).toFloat()
            val particleR = ((if (i % 2 == 0) 3.1f else 2.4f) * (1f - 0.55f * impactRaw)).coerceAtLeast(0.9f).dp.toPx()
            val col = if (i % 2 == 0) XiangqiColors.GoldHighlight else Color(0xFFFFF5CC)
            drawCircle(
                color = col.copy(alpha = 0.96f * inv),
                radius = particleR,
                center = Offset(px, py)
            )
        }
    }

    // 2. 被吃棋子受击弹开、旋转 ~32°、缩小至 0.4x 并淡出退场
    val victimRaw = ((t - 0.14f) / 0.30f).coerceIn(0f, 1f)
    val victimEase = 1f - (1f - victimRaw).pow(2)
    val victimAlpha = if (t < 0.14f) 1.0f else (0.95f * (1f - victimRaw).pow(1.3f)).coerceIn(0f, 1f)
    val victimRadius = pieceRadius * (if (t < 0.14f) 1.0f else (1.0f - 0.60f * victimEase))
    val victimRot = if (t < 0.14f) 0f else (32f * victimEase)
    val victimCenter = if (t < 0.14f) {
        toPt
    } else {
        Offset(
            toPt.x + d * 0.48f * victimEase,
            toPt.y - d * 0.38f * victimEase - sin(victimRaw * PI.toFloat()) * d * 0.18f
        )
    }
    if (victimAlpha > 0.01f && victimRadius > 2f) {
        rotate(degrees = victimRot, pivot = victimCenter) {
            drawWoodPieceBitmap(
                bitmap = capturedBitmap,
                center = victimCenter,
                radius = victimRadius,
                isSelected = false,
                isLifted = false,
                alpha = victimAlpha
            )
        }
    }

    // 3. 攻方棋子「放大拍下 + 弹性回弹」（0.00~0.14s 抬高放大至 1.28x 飞抵目标，0.14~0.15s 砸落 1.0x，0.15~0.25s 回弹 1.0->1.08->1.0）
    if (t < 0.255f && attackerBitmap != null) {
        val attackerPos = if (t < 0.14f) {
            val u = t / 0.14f
            val eu = 1f - (1f - u).pow(2)
            val arcLift = sin(u * PI.toFloat()) * cellSize * 0.42f
            Offset(
                fromPt.x + (toPt.x - fromPt.x) * eu,
                fromPt.y + (toPt.y - fromPt.y) * eu - arcLift
            )
        } else {
            toPt
        }
        val liftFactor = if (t < 0.14f) sin((t / 0.14f) * PI.toFloat()) else 0f
        val attackerScale = when {
            t < 0.11f -> 1.0f + 0.28f * sin((t / 0.11f) * (PI.toFloat() * 0.5f))
            t < 0.15f -> 1.28f - 0.28f * ((t - 0.11f) / 0.04f)
            t < 0.25f -> 1.0f + 0.08f * sin(((t - 0.15f) / 0.10f) * PI.toFloat())
            else -> 1.0f
        }

        // 抬起时同步偏移并柔化投影
        val shadowX = attackerPos.x + (1.2f + 4.5f * liftFactor).dp.toPx()
        val shadowY = attackerPos.y + (2.8f + 11.0f * liftFactor).dp.toPx()
        val shadowW = d * (1.04f + 0.24f * liftFactor)
        val shadowH = d * (0.90f + 0.20f * liftFactor)
        drawOval(
            brush = Brush.radialGradient(
                colors = listOf(
                    Color(0xFF38210A).copy(alpha = (0.32f - 0.10f * liftFactor).coerceIn(0.15f, 0.36f)),
                    Color(0xFF38210A).copy(alpha = 0f)
                ),
                center = Offset(shadowX, shadowY),
                radius = pieceRadius * (1.08f + 0.26f * liftFactor)
            ),
            topLeft = Offset(shadowX - shadowW * 0.5f, shadowY - shadowH * 0.5f),
            size = Size(shadowW, shadowH)
        )

        val drawR = pieceRadius * attackerScale
        val diameterPx = (drawR * 2f).roundToInt().coerceAtLeast(1)
        drawImage(
            image = attackerBitmap,
            dstOffset = IntOffset((attackerPos.x - drawR).roundToInt(), (attackerPos.y - drawR).roundToInt()),
            dstSize = IntSize(diameterPx, diameterPx),
            filterQuality = FilterQuality.High
        )
    }

    // 4. 放大 40% 朱红色毛笔「吃」字（1.45x -> 1.0x 悬停 0.25s 后上浮淡出）
    if (t >= 0.14f) {
        val stampScale = when {
            t < 0.20f -> 1.45f - 0.45f * ((t - 0.14f) / 0.06f).coerceIn(0f, 1f)
            t < 0.45f -> 1.0f
            else -> 1.0f + 0.08f * ((t - 0.45f) / 0.07f).coerceIn(0f, 1f)
        }
        val stampAlpha = when {
            t < 0.18f -> (0.35f + ((t - 0.14f) / 0.04f) * 0.65f).coerceIn(0f, 1f)
            t < 0.45f -> 1.0f
            else -> (1.0f - (t - 0.45f) / 0.07f).coerceIn(0f, 1f)
        }
        val stampCenterY = if (t < 0.45f) {
            toPt.y - d * 0.46f
        } else {
            val u = ((t - 0.45f) / 0.07f).coerceIn(0f, 1f)
            toPt.y - d * (0.46f + 0.42f * u)
        }

        if (stampAlpha > 0.01f) {
            glyphPaint.textSize = d * 1.02f * stampScale
            val fm = glyphPaint.fontMetrics
            val baseline = stampCenterY - (fm.ascent + fm.descent) * 0.5f
            val outlineShift = 1.8.dp.toPx()

            drawIntoCanvas { canvas ->
                glyphPaint.color = XiangqiColors.PaperBg.copy(alpha = 0.95f * stampAlpha).toArgb()
                canvas.nativeCanvas.drawText("吃", toPt.x + outlineShift, baseline + outlineShift, glyphPaint)
                canvas.nativeCanvas.drawText("吃", toPt.x - outlineShift * 0.78f, baseline - outlineShift * 0.78f, glyphPaint)

                glyphPaint.color = XiangqiColors.Vermilion.copy(alpha = stampAlpha).toArgb()
                canvas.nativeCanvas.drawText("吃", toPt.x, baseline, glyphPaint)
            }
        }
    }
}

private fun DrawScope.drawCornerBrackets(center: Offset, boxSize: Float, color: Color) {
    val half = boxSize * 0.5f
    val arm = boxSize * 0.24f
    val l = center.x - half
    val r = center.x + half
    val t = center.y - half
    val b = center.y + half
    val p = Path().apply {
        moveTo(l, t + arm); lineTo(l, t); lineTo(l + arm, t)
        moveTo(r - arm, t); lineTo(r, t); lineTo(r, t + arm)
        moveTo(l, b - arm); lineTo(l, b); lineTo(l + arm, b)
        moveTo(r - arm, b); lineTo(r, b); lineTo(r, b - arm)
    }
    drawPath(
        p,
        color = color.copy(alpha = 0.92f),
        style = Stroke(width = 2.1.dp.toPx(), cap = StrokeCap.Round, join = StrokeJoin.Round)
    )
}
