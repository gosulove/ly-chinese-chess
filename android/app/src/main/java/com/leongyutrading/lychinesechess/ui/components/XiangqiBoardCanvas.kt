package com.leongyutrading.lychinesechess.ui.components

import android.graphics.Paint
import android.graphics.Typeface
import androidx.compose.animation.core.Animatable
import androidx.compose.animation.core.FastOutSlowInEasing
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
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.PathEffect
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.StrokeJoin
import androidx.compose.ui.graphics.drawscope.DrawScope
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.drawscope.clipPath
import androidx.compose.ui.graphics.drawscope.drawIntoCanvas
import androidx.compose.ui.graphics.drawscope.rotate
import androidx.compose.ui.graphics.nativeCanvas
import androidx.compose.ui.graphics.toArgb
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.unit.dp
import com.leongyutrading.lychinesechess.core.model.BoardPos
import com.leongyutrading.lychinesechess.core.model.CaptureEffectEvent
import com.leongyutrading.lychinesechess.core.model.ChessMove
import com.leongyutrading.lychinesechess.core.model.Piece
import com.leongyutrading.lychinesechess.core.model.PieceColor
import com.leongyutrading.lychinesechess.ui.theme.XiangqiColors
import kotlin.math.cos
import kotlin.math.hypot
import kotlin.math.roundToInt
import kotlin.math.sin

/**
 * 9×10 放大版浅色竹木纹中国象棋交互棋盘
 * 含高清 2.5D 立体实木棋子、加宽无遮挡「楚河汉界」河界槽、0.32s 利落吃子动效与防误触拖拽走子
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

    // 0.32s 吃子动效进度（0 -> 1）
    val captureProgress = remember { Animatable(1f) }
    LaunchedEffect(captureEffect?.id) {
        if (captureEffect != null) {
            captureProgress.snapTo(0f)
            captureProgress.animateTo(
                targetValue = 1f,
                animationSpec = tween(durationMillis = 320, easing = FastOutSlowInEasing)
            )
        } else {
            captureProgress.snapTo(1f)
        }
    }

    val riverPaint = remember {
        Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = XiangqiColors.BoardLine.copy(alpha = 0.85f).toArgb()
            textAlign = Paint.Align.CENTER
            typeface = Typeface.create(Typeface.SERIF, Typeface.BOLD)
        }
    }
    val piecePaint = remember {
        Paint(Paint.ANTI_ALIAS_FLAG).apply {
            textAlign = Paint.Align.CENTER
            typeface = Typeface.create(Typeface.SERIF, Typeface.BOLD)
            isFakeBoldText = true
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
        modifier = modifier.aspectRatio(BoardGeom.WIDTH_UNITS / BoardGeom.HEIGHT_UNITS)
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

            // 1. 浅色竹木外框与内面竹纹底板 + 清晰无遮挡河界
            drawBambooBoard(metrics, flipped, riverPaint)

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

            // 4. 高清 2.5D 立体实木棋子层
            for (idx in squares.indices) {
                val piece = squares[idx] ?: continue
                val pos = BoardPos.fromIndex(idx)
                val isDraggingThis = activeDragPos == pos
                val isSelected = selectedPos == pos && !isDraggingThis
                val pt = metrics.point(pos, flipped)

                drawSculptedWoodPiece(
                    piece = piece,
                    center = pt,
                    radius = metrics.pieceRadius * (if (isSelected) 1.06f else 1.0f),
                    isSelected = isSelected,
                    isLifted = false,
                    alpha = if (isDraggingThis) 0.25f else 1.0f,
                    paint = piecePaint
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

            // 6. 吃子瞬间 0.32s 利落动效层（冲击波 + 细碎微光 + 被吃子倾斜退场 + 「吃」字浮现）
            if (captureEffect != null && captureProgress.value < 0.995f) {
                val center = metrics.point(captureEffect.position, flipped)
                drawCaptureEffect(
                    event = captureEffect,
                    center = center,
                    pieceRadius = metrics.pieceRadius,
                    progress = captureProgress.value,
                    piecePaint = piecePaint,
                    glyphPaint = captureGlyphPaint
                )
            }

            // 7. 正在拖拽中的浮起 2.5D 棋子
            val dragPos = activeDragPos
            if (dragPos != null) {
                val dragPiece = squares.getOrNull(dragPos.index)
                if (dragPiece != null) {
                    val liftedCenter = Offset(dragCurrentPt.x, dragCurrentPt.y - metrics.cellSize * 0.32f)
                    drawSculptedWoodPiece(
                        piece = dragPiece,
                        center = liftedCenter,
                        radius = metrics.pieceRadius * 1.13f,
                        isSelected = true,
                        isLifted = true,
                        alpha = 1.0f,
                        paint = piecePaint
                    )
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
    val cellSize: Float
    val riverHeight: Float
    val paddingX: Float
    val paddingY: Float
    val pieceRadius: Float

    init {
        val ratio = WIDTH_UNITS / HEIGHT_UNITS
        val fittedW = minOf(canvasWidth, canvasHeight * ratio).coerceAtLeast(1f)
        val fittedH = fittedW / ratio
        boardWidth = fittedW
        boardHeight = fittedH
        originX = (canvasWidth - fittedW) * 0.5f
        originY = (canvasHeight - fittedH) * 0.5f

        cellSize = fittedW / WIDTH_UNITS
        riverHeight = cellSize * RIVER_UNITS
        paddingX = originX + (fittedW - cellSize * 8f) * 0.5f
        paddingY = originY + (fittedH - (cellSize * 8f + riverHeight)) * 0.5f
        pieceRadius = cellSize * 0.47f
    }

    fun yForDisplayRow(row: Int): Float = if (row <= 4) {
        paddingY + row * cellSize
    } else {
        paddingY + (row - 1) * cellSize + riverHeight
    }

    val riverTopY: Float get() = yForDisplayRow(4)
    val riverBottomY: Float get() = yForDisplayRow(5)

    // 考虑第 4 行 2.5D 棋子底部圆柱厚度略向下延伸，文字中心偏下 0.03 格视觉居中且永不压字
    val riverTextCenterY: Float get() = (riverTopY + riverBottomY) * 0.5f + cellSize * 0.03f

    fun point(pos: BoardPos, flipped: Boolean): Offset {
        val col = if (flipped) 8 - pos.col else pos.col
        val row = if (flipped) 9 - pos.row else pos.row
        return Offset(paddingX + col * cellSize, yForDisplayRow(row))
    }

    fun nearestPos(pt: Offset, flipped: Boolean, maxDistFactor: Float): BoardPos? {
        val col = ((pt.x - paddingX) / cellSize).roundToInt()
        if (col !in 0..8) return null
        val cx = paddingX + col * cellSize

        var bestRow = -1
        var bestDist = Float.MAX_VALUE
        for (row in 0..9) {
            val cy = yForDisplayRow(row)
            val d = hypot(pt.x - cx, pt.y - cy)
            if (d < bestDist) {
                bestDist = d
                bestRow = row
            }
        }
        if (bestRow < 0 || bestDist > cellSize * maxDistFactor) return null

        val actualCol = if (flipped) 8 - col else col
        val actualRow = if (flipped) 9 - bestRow else bestRow
        return BoardPos(row = actualRow, col = actualCol)
    }

    companion object {
        const val WIDTH_UNITS = 9.06f
        const val RIVER_UNITS = 1.38f
        const val HEIGHT_UNITS = 10.48f
    }
}

private fun DrawScope.drawBambooBoard(metrics: BoardGeom, flipped: Boolean, riverPaint: Paint) {
    val corner = CornerRadius(11.dp.toPx(), 11.dp.toPx())
    val boardTopLeft = Offset(metrics.originX, metrics.originY)
    val boardSize = Size(metrics.boardWidth, metrics.boardHeight)

    // 外竹木边框立体倒角
    drawRoundRect(
        brush = Brush.linearGradient(
            colors = listOf(XiangqiColors.BambooFrameLight, XiangqiColors.BambooFrameDark),
            start = boardTopLeft,
            end = Offset(boardTopLeft.x + boardSize.width, boardTopLeft.y + boardSize.height)
        ),
        topLeft = boardTopLeft,
        size = boardSize,
        cornerRadius = corner
    )
    drawRoundRect(
        color = XiangqiColors.BoardOuterGroove.copy(alpha = 0.68f),
        topLeft = boardTopLeft,
        size = boardSize,
        cornerRadius = corner,
        style = Stroke(width = 1.5.dp.toPx())
    )

    val inset = 4.dp.toPx()
    val innerRect = Rect(
        boardTopLeft.x + inset,
        boardTopLeft.y + inset,
        boardTopLeft.x + boardSize.width - inset,
        boardTopLeft.y + boardSize.height - inset
    )
    val innerPath = Path().apply {
        addRoundRect(RoundRect(innerRect, CornerRadius(8.dp.toPx(), 8.dp.toPx())))
    }

    clipPath(innerPath) {
        drawRect(
            brush = Brush.linearGradient(
                colors = listOf(XiangqiColors.BambooBoardTop, XiangqiColors.BambooBoardBottom),
                start = Offset(innerRect.left, innerRect.top),
                end = Offset(innerRect.right, innerRect.bottom)
            ),
            topLeft = Offset(innerRect.left, innerRect.top),
            size = Size(innerRect.width, innerRect.height)
        )

        val strips = 18
        val stripW = innerRect.width / strips
        for (i in 0 until strips) {
            val x = innerRect.left + i * stripW
            val alpha = if (i % 2 == 0) 0.036f else 0.015f
            drawRect(
                color = Color(0xFF8C5C29).copy(alpha = alpha),
                topLeft = Offset(x, innerRect.top),
                size = Size(stripW, innerRect.height)
            )
            drawLine(
                color = Color(0xFF7A4C1F).copy(alpha = 0.08f),
                start = Offset(x, innerRect.top),
                end = Offset(x, innerRect.bottom),
                strokeWidth = 0.8f
            )
        }
    }

    val left = metrics.paddingX
    val right = metrics.paddingX + 8f * metrics.cellSize
    val top = metrics.yForDisplayRow(0)
    val bottom = metrics.yForDisplayRow(9)
    val cell = metrics.cellSize
    val lineColor = XiangqiColors.BoardLine

    // 棋盘双层外框线
    val pad = 3.5.dp.toPx()
    drawRect(
        color = lineColor.copy(alpha = 0.90f),
        topLeft = Offset(left - pad, top - pad),
        size = Size((right - left) + pad * 2f, (bottom - top) + pad * 2f),
        style = Stroke(width = 2.dp.toPx())
    )

    // 10 条横线
    for (row in 0..9) {
        val y = metrics.yForDisplayRow(row)
        drawLine(
            color = lineColor,
            start = Offset(left, y),
            end = Offset(right, y),
            strokeWidth = (if (row == 0 || row == 9) 1.55f else 1.05f).dp.toPx()
        )
    }

    // 9 条竖线（两侧边线贯通，中间 7 条在楚河汉界断开）
    val riverTop = metrics.riverTopY
    val riverBottom = metrics.riverBottomY
    for (col in 0..8) {
        val x = left + col * cell
        if (col == 0 || col == 8) {
            drawLine(lineColor, Offset(x, top), Offset(x, bottom), strokeWidth = 1.55.dp.toPx())
        } else {
            drawLine(lineColor, Offset(x, top), Offset(x, riverTop), strokeWidth = 1.05.dp.toPx())
            drawLine(lineColor, Offset(x, riverBottom), Offset(x, bottom), strokeWidth = 1.05.dp.toPx())
        }
    }

    // 上下九宫斜线
    fun drawPalace(startRow: Int) {
        val pL = left + 3f * cell
        val pR = left + 5f * cell
        val pT = metrics.yForDisplayRow(startRow)
        val pB = metrics.yForDisplayRow(startRow + 2)
        drawLine(lineColor.copy(alpha = 0.9f), Offset(pL, pT), Offset(pR, pB), strokeWidth = 1.05.dp.toPx())
        drawLine(lineColor.copy(alpha = 0.9f), Offset(pR, pT), Offset(pL, pB), strokeWidth = 1.05.dp.toPx())
    }
    drawPalace(0)
    drawPalace(7)

    // 炮位与兵卒位星位折角标记
    val stars = arrayOf(
        1 to 2, 7 to 2, 1 to 7, 7 to 7,
        0 to 3, 2 to 3, 4 to 3, 6 to 3, 8 to 3,
        0 to 6, 2 to 6, 4 to 6, 6 to 6, 8 to 6
    )
    val gap = maxOf(2.8.dp.toPx(), cell * 0.085f)
    val arm = maxOf(5.dp.toPx(), cell * 0.16f)
    for ((sc, sr) in stars) {
        val cx = left + sc * cell
        val cy = metrics.yForDisplayRow(sr)
        fun corner(dx: Int, dy: Int) {
            val p = Path().apply {
                moveTo(cx + dx * (gap + arm), cy + dy * gap)
                lineTo(cx + dx * gap, cy + dy * gap)
                lineTo(cx + dx * gap, cy + dy * (gap + arm))
            }
            drawPath(p, color = lineColor.copy(alpha = 0.82f), style = Stroke(width = 1.dp.toPx()))
        }
        if (sc > 0) { corner(-1, -1); corner(-1, 1) }
        if (sc < 8) { corner(1, -1); corner(1, 1) }
    }

    // 「楚河」「汉界」书法国风字体（居中落在加宽河界无遮挡区，过河兵/卒绝不压字）
    riverPaint.textSize = maxOf(14.dp.toPx(), cell * 0.39f)
    val fm = riverPaint.fontMetrics
    val textBaselineY = metrics.riverTextCenterY - (fm.ascent + fm.descent) * 0.5f
    val leftLabel = if (flipped) "汉 界" else "楚 河"
    val rightLabel = if (flipped) "楚 河" else "汉 界"
    drawIntoCanvas { canvas ->
        canvas.nativeCanvas.drawText(leftLabel, left + 2f * cell, textBaselineY, riverPaint)
        canvas.nativeCanvas.drawText(rightLabel, left + 6f * cell, textBaselineY, riverPaint)
    }
}

/**
 * 高清 2.5D 立体实木棋子：
 * 厚重圆柱木质侧壁 + 倒角斜面 + 顶面细微年轮木纹 + 左上高光弧边 + 阴刻凹陷漆字 + 棋盘柔和投射阴影
 */
private fun DrawScope.drawSculptedWoodPiece(
    piece: Piece,
    center: Offset,
    radius: Float,
    isSelected: Boolean,
    isLifted: Boolean,
    alpha: Float,
    paint: Paint
) {
    val isRed = piece.color == PieceColor.RED
    val glyphColor = if (isRed) Color(0xFFAD1F17) else Color(0xFF171513)
    val thickness = radius * 0.22f
    val liftY = when {
        isLifted -> -3.5.dp.toPx()
        isSelected -> -2.dp.toPx()
        else -> 0f
    }
    val topCenter = Offset(center.x, center.y + liftY)
    val sideCenter = Offset(center.x, center.y + thickness + liftY)

    // 1. 选中金色发光外环
    if (isSelected) {
        val haloCenter = Offset(center.x, center.y + thickness * 0.35f + liftY)
        drawCircle(
            brush = Brush.radialGradient(
                colors = listOf(
                    XiangqiColors.GoldHighlight.copy(alpha = 0.44f * alpha),
                    XiangqiColors.GoldHighlight.copy(alpha = 0f)
                ),
                center = haloCenter,
                radius = radius * 1.32f
            ),
            radius = radius * 1.32f,
            center = haloCenter
        )
        drawCircle(
            color = XiangqiColors.GoldHighlight.copy(alpha = alpha),
            radius = radius * 1.09f,
            center = Offset(center.x, center.y + thickness * 0.25f + liftY),
            style = Stroke(width = 2.5.dp.toPx())
        )
    }

    // 2. 底部棋盘柔和投射阴影
    val shadowX = center.x + (if (isLifted) 2.5f else 1.2f).dp.toPx()
    val shadowY = center.y + thickness + (if (isLifted) 7.5f else if (isSelected) 5.2f else 3.2f).dp.toPx()
    val shadowW = radius * 2.16f
    val shadowH = radius * 1.88f
    drawOval(
        brush = Brush.radialGradient(
            colors = listOf(
                Color(0xFF3D260D).copy(alpha = (if (isSelected) 0.38f else 0.34f) * alpha),
                Color(0xFF3D260D).copy(alpha = 0f)
            ),
            center = Offset(shadowX, shadowY),
            radius = radius * 1.12f
        ),
        topLeft = Offset(shadowX - shadowW * 0.5f, shadowY - shadowH * 0.5f),
        size = Size(shadowW, shadowH)
    )

    // 3. 厚重圆柱体木质侧壁（榉木/红木立体侧边）
    drawCircle(
        brush = Brush.horizontalGradient(
            colors = listOf(
                Color(0xFFDAB177).copy(alpha = alpha),
                Color(0xFFB9884F).copy(alpha = alpha),
                Color(0xFF885D31).copy(alpha = alpha)
            ),
            startX = sideCenter.x - radius,
            endX = sideCenter.x + radius
        ),
        radius = radius,
        center = sideCenter
    )
    drawCircle(
        color = Color(0xFF6B4623).copy(alpha = 0.85f * alpha),
        radius = radius,
        center = sideCenter,
        style = Stroke(width = 1.dp.toPx())
    )

    // 4. 外倒角斜面环
    drawCircle(
        brush = Brush.linearGradient(
            colors = listOf(
                Color(0xFFFCF0D5).copy(alpha = alpha),
                Color(0xFFDBB57E).copy(alpha = alpha),
                Color(0xFFB68953).copy(alpha = alpha)
            ),
            start = Offset(topCenter.x - radius, topCenter.y - radius),
            end = Offset(topCenter.x + radius, topCenter.y + radius)
        ),
        radius = radius,
        center = topCenter
    )

    // 5. 顶面温润实木基底
    val innerFaceRadius = radius * 0.93f
    drawCircle(
        brush = Brush.radialGradient(
            colors = listOf(
                Color(0xFFFDF4DF).copy(alpha = alpha),
                Color(0xFFF4E2BE).copy(alpha = alpha),
                Color(0xFFE0C08E).copy(alpha = alpha)
            ),
            center = Offset(topCenter.x - radius * 0.34f, topCenter.y - radius * 0.44f),
            radius = radius * 1.24f
        ),
        radius = innerFaceRadius,
        center = topCenter
    )

    // 6. 顶面细微实木年轮纹路（裁切于顶面圆内）
    val grainClip = Path().apply {
        addOval(
            Rect(
                topCenter.x - innerFaceRadius,
                topCenter.y - innerFaceRadius,
                topCenter.x + innerFaceRadius,
                topCenter.y + innerFaceRadius
            )
        )
    }
    clipPath(grainClip) {
        val grainColor = Color(0xFF8F612E).copy(alpha = 0.07f * alpha)
        val startX = topCenter.x - innerFaceRadius
        val endX = topCenter.x + innerFaceRadius
        for (i in 0 until 7) {
            val frac = -0.68f + i * 0.23f
            val y = topCenter.y + innerFaceRadius * frac
            val p = Path().apply {
                moveTo(startX, y)
                quadraticTo(
                    topCenter.x,
                    y + (if (i % 2 == 0) -2.2f else 2.2f).dp.toPx(),
                    endX,
                    y + (if (i % 2 == 0) 1.8f else -1.5f).dp.toPx()
                )
            }
            drawPath(p, color = grainColor, style = Stroke(width = 0.9.dp.toPx()))
        }
    }

    // 7. 顶部左上侧细腻高光弧边（Specular Highlight）
    val specRadius = radius * 0.91f
    drawArc(
        color = Color.White.copy(alpha = 0.68f * alpha),
        startAngle = 196f,
        sweepAngle = 98f,
        useCenter = false,
        topLeft = Offset(topCenter.x - specRadius, topCenter.y - specRadius),
        size = Size(specRadius * 2f, specRadius * 2f),
        style = Stroke(width = maxOf(1.4.dp.toPx(), radius * 0.082f), cap = StrokeCap.Round)
    )

    // 顶面外细木沿
    drawCircle(
        color = Color(0xFF966D3D).copy(alpha = 0.72f * alpha),
        radius = radius,
        center = topCenter,
        style = Stroke(width = 0.9.dp.toPx())
    )

    // 8. 阴刻内凹双圈（右下受光反光 + 主刻槽环）
    val grooveRadius = radius * 0.79f
    drawCircle(
        color = Color.White.copy(alpha = 0.52f * alpha),
        radius = grooveRadius,
        center = Offset(topCenter.x + 0.6.dp.toPx(), topCenter.y + 0.7.dp.toPx()),
        style = Stroke(width = 1.dp.toPx())
    )
    drawCircle(
        color = glyphColor.copy(alpha = (if (isRed) 0.62f else 0.52f) * alpha),
        radius = grooveRadius,
        center = topCenter,
        style = Stroke(width = 1.2.dp.toPx())
    )

    // 9. 阴刻凹陷加粗漆字（底边高光 + 内槽微影 + 锐利主漆字）
    paint.textSize = radius * 1.12f
    val fm = paint.fontMetrics
    val baseY = topCenter.y - (fm.ascent + fm.descent) * 0.5f - 0.3.dp.toPx()
    val hiDx = 0.7.dp.toPx()
    val hiDy = 0.9.dp.toPx()
    val shDx = -0.45.dp.toPx()
    val shDy = -0.55.dp.toPx()

    drawIntoCanvas { canvas ->
        paint.color = Color(0xFFFFF9E8).copy(alpha = 0.72f * alpha).toArgb()
        canvas.nativeCanvas.drawText(piece.character, topCenter.x + hiDx, baseY + hiDy, paint)

        paint.color = Color.Black.copy(alpha = (if (isRed) 0.24f else 0.32f) * alpha).toArgb()
        canvas.nativeCanvas.drawText(piece.character, topCenter.x + shDx, baseY + shDy, paint)

        paint.color = glyphColor.copy(alpha = alpha).toArgb()
        canvas.nativeCanvas.drawText(piece.character, topCenter.x, baseY, paint)
    }
}

/**
 * 0.32s 利落吃子动效：金色冲击波扩散环 + 8 颗细碎微光 + 被吃子倾斜退场 + 朱红毛笔「吃」字浮现
 */
private fun DrawScope.drawCaptureEffect(
    event: CaptureEffectEvent,
    center: Offset,
    pieceRadius: Float,
    progress: Float,
    piecePaint: Paint,
    glyphPaint: Paint
) {
    val p = progress.coerceIn(0f, 1f)
    val inv = 1f - p
    val d = pieceRadius * 2f

    // 1. 柔和金色冲击波扩散环
    val ringRadius = pieceRadius * (0.62f + 1.43f * p)
    val ringStroke = (3.8f - 2.8f * p).dp.toPx()
    drawCircle(
        color = XiangqiColors.GoldHighlight.copy(alpha = 0.92f * inv),
        radius = ringRadius,
        center = center,
        style = Stroke(width = ringStroke)
    )

    // 内圈金色瞬间光晕
    val glowRadius = pieceRadius * (0.72f + 0.73f * p)
    drawCircle(
        brush = Brush.radialGradient(
            colors = listOf(
                XiangqiColors.GoldHighlight.copy(alpha = 0.45f * inv),
                XiangqiColors.GoldAccent.copy(alpha = 0f)
            ),
            center = center,
            radius = glowRadius
        ),
        radius = glowRadius,
        center = center
    )

    // 8 颗细碎金色微光粒子
    val angles = floatArrayOf(18f, 62f, 108f, 152f, 198f, 242f, 288f, 332f)
    for (i in angles.indices) {
        val rad = Math.toRadians(angles[i].toDouble())
        val distFactor = if (i % 2 == 0) 0.98f else 0.82f
        val dist = d * (0.28f + (distFactor - 0.28f) * p)
        val px = center.x + (cos(rad) * dist).toFloat()
        val py = center.y + (sin(rad) * dist).toFloat()
        val particleR = (2.8f - 1.5f * p).dp.toPx()
        val col = if (i % 2 == 0) XiangqiColors.GoldHighlight else Color(0xFFFFF2C2)
        drawCircle(
            color = col.copy(alpha = 0.95f * inv),
            radius = particleR,
            center = Offset(px, py)
        )
    }

    // 2. 被吃棋子微微倾斜、缩小并淡出退场
    val victimCenter = Offset(
        center.x + d * 0.22f * p,
        center.y - d * 0.14f * p
    )
    val victimRadius = pieceRadius * (0.96f - 0.52f * p)
    val victimAlpha = (0.88f * inv).coerceIn(0f, 1f)
    if (victimAlpha > 0.02f && victimRadius > 2f) {
        rotate(degrees = 20f * p, pivot = victimCenter) {
            drawSculptedWoodPiece(
                piece = event.capturedPiece,
                center = victimCenter,
                radius = victimRadius,
                isSelected = false,
                isLifted = false,
                alpha = victimAlpha,
                paint = piecePaint
            )
        }
    }

    // 3. 朱红色毛笔「吃」字轻飘上浮后自然消散
    val glyphAlpha = (0.98f * inv).coerceIn(0f, 1f)
    if (glyphAlpha > 0.02f) {
        val glyphScale = 0.72f + 0.44f * p
        val glyphCenterY = center.y - d * (0.22f + 0.66f * p)
        glyphPaint.textSize = d * 0.72f * glyphScale
        val fm = glyphPaint.fontMetrics
        val baseline = glyphCenterY - (fm.ascent + fm.descent) * 0.5f
        val outlineShift = 1.4.dp.toPx()

        drawIntoCanvas { canvas ->
            // 暖宣纸微描边衬底，确保红字在棋盘/棋子上清晰利落
            glyphPaint.color = XiangqiColors.PaperBg.copy(alpha = 0.92f * glyphAlpha).toArgb()
            canvas.nativeCanvas.drawText("吃", center.x + outlineShift, baseline + outlineShift, glyphPaint)
            canvas.nativeCanvas.drawText("吃", center.x - outlineShift * 0.7f, baseline - outlineShift * 0.7f, glyphPaint)

            glyphPaint.color = XiangqiColors.Vermilion.copy(alpha = glyphAlpha).toArgb()
            canvas.nativeCanvas.drawText("吃", center.x, baseline, glyphPaint)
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
