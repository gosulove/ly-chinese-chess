package com.leongyutrading.lychinesechess.ui.components

import android.graphics.Paint
import android.graphics.Typeface
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.gestures.awaitEachGesture
import androidx.compose.foundation.gestures.awaitFirstDown
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.aspectRatio
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Rect
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.PathEffect
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.drawscope.DrawScope
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.drawscope.clipPath
import androidx.compose.ui.graphics.drawscope.drawIntoCanvas
import androidx.compose.ui.graphics.nativeCanvas
import androidx.compose.ui.graphics.toArgb
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.unit.dp
import com.leongyutrading.lychinesechess.core.model.BoardPos
import com.leongyutrading.lychinesechess.core.model.ChessMove
import com.leongyutrading.lychinesechess.core.model.Piece
import com.leongyutrading.lychinesechess.core.model.PieceColor
import com.leongyutrading.lychinesechess.ui.theme.XiangqiColors
import kotlin.math.hypot
import kotlin.math.roundToInt

/**
 * 9×10 标准浅色竹木纹中国象棋交互棋盘（供人机与好友切磋共用，支持点选与防误触拖拽走子）
 */
@Composable
fun XiangqiBoardCanvas(
    squares: List<Piece?>,
    playerSide: PieceColor,
    selectedPos: BoardPos?,
    legalTargets: Set<BoardPos>,
    lastMove: ChessMove?,
    hintMove: ChessMove? = null,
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

    val riverPaint = remember {
        Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = XiangqiColors.BoardLine.copy(alpha = 0.86f).toArgb()
            textAlign = Paint.Align.CENTER
            typeface = Typeface.create(Typeface.SERIF, Typeface.BOLD)
        }
    }
    val piecePaint = remember {
        Paint(Paint.ANTI_ALIAS_FLAG).apply {
            textAlign = Paint.Align.CENTER
            typeface = Typeface.create(Typeface.SERIF, Typeface.BOLD)
        }
    }

    Box(
        modifier = modifier.aspectRatio(9.35f / 10.35f)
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
                        val startPos = metrics.nearestPos(down.position, flipped, 0.48f)
                        var draggingFrom: BoardPos? = null
                        var lastPt = down.position

                        while (true) {
                            val event = awaitPointerEvent()
                            val change = event.changes.firstOrNull() ?: break
                            lastPt = change.position

                            if (!change.pressed) {
                                if (draggingFrom != null) {
                                    val aim = Offset(lastPt.x, lastPt.y - metrics.cellSize * 0.18f)
                                    val drop = dragHoverTarget ?: metrics.nearestPos(aim, flipped, 0.55f)
                                    if (drop != null && latestTargets.contains(drop)) {
                                        latestOnDragMove(draggingFrom, drop)
                                    }
                                } else {
                                    val tapped = metrics.nearestPos(lastPt, flipped, 0.48f)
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
                                val hovered = metrics.nearestPos(aim, flipped, 0.55f)
                                dragHoverTarget = if (hovered != null && latestTargets.contains(hovered)) hovered else null
                            }
                        }
                    }
                }
        ) {
            val metrics = BoardGeom(size.width, size.height)
            val flipped = playerSide == PieceColor.BLACK

            // 1. 浅色竹木外框与内面竹纹底板
            drawBambooBoard(metrics, flipped, riverPaint)

            // 2. 上一手起止标记框
            if (lastMove != null) {
                drawCornerBrackets(metrics.point(lastMove.from, flipped), metrics.pieceRadius * 1.92f, XiangqiColors.GoldAccent)
                drawCornerBrackets(metrics.point(lastMove.to, flipped), metrics.pieceRadius * 1.92f, XiangqiColors.Vermilion.copy(alpha = 0.85f))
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

            // 4. 棋子层
            for (idx in squares.indices) {
                val piece = squares[idx] ?: continue
                val pos = BoardPos.fromIndex(idx)
                val isDraggingThis = activeDragPos == pos
                val isSelected = selectedPos == pos && !isDraggingThis
                val pt = metrics.point(pos, flipped)

                drawWoodenPiece(
                    piece = piece,
                    center = pt,
                    radius = metrics.pieceRadius * (if (isSelected) 1.07f else 1.0f),
                    isSelected = isSelected,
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
                    val dotRadius = metrics.pieceRadius * (if (isHovered) 0.42f else 0.32f)
                    drawCircle(
                        color = XiangqiColors.GoldAccent.copy(alpha = if (isHovered) 0.92f else 0.74f),
                        radius = dotRadius,
                        center = pt
                    )
                    drawCircle(
                        color = Color.White.copy(alpha = 0.65f),
                        radius = dotRadius,
                        center = pt,
                        style = Stroke(width = 1.dp.toPx())
                    )
                }
            }

            // 6. 正在拖拽中的浮起棋子
            val dragPos = activeDragPos
            if (dragPos != null) {
                val dragPiece = squares.getOrNull(dragPos.index)
                if (dragPiece != null) {
                    val liftedCenter = Offset(dragCurrentPt.x, dragCurrentPt.y - metrics.cellSize * 0.32f)
                    drawWoodenPiece(
                        piece = dragPiece,
                        center = liftedCenter,
                        radius = metrics.pieceRadius * 1.15f,
                        isSelected = true,
                        alpha = 1.0f,
                        paint = piecePaint
                    )
                }
            }
        }
    }
}

private class BoardGeom(val width: Float, val height: Float) {
    val cellSize: Float = width / 9.35f
    val paddingX: Float = (width - cellSize * 8f) * 0.5f
    val paddingY: Float = (height - cellSize * 9f) * 0.5f
    val pieceRadius: Float = cellSize * 0.445f

    fun point(pos: BoardPos, flipped: Boolean): Offset {
        val col = if (flipped) 8 - pos.col else pos.col
        val row = if (flipped) 9 - pos.row else pos.row
        return Offset(paddingX + col * cellSize, paddingY + row * cellSize)
    }

    fun nearestPos(pt: Offset, flipped: Boolean, maxDistFactor: Float): BoardPos? {
        val col = ((pt.x - paddingX) / cellSize).roundToInt()
        val row = ((pt.y - paddingY) / cellSize).roundToInt()
        if (col !in 0..8 || row !in 0..9) return null
        val center = Offset(paddingX + col * cellSize, paddingY + row * cellSize)
        if (hypot(pt.x - center.x, pt.y - center.y) > cellSize * maxDistFactor) return null
        val actualCol = if (flipped) 8 - col else col
        val actualRow = if (flipped) 9 - row else row
        return BoardPos(row = actualRow, col = actualCol)
    }
}

private fun DrawScope.drawBambooBoard(metrics: BoardGeom, flipped: Boolean, riverPaint: Paint) {
    val corner = CornerRadius(12.dp.toPx(), 12.dp.toPx())
    // 外木框
    drawRoundRect(
        brush = Brush.linearGradient(
            colors = listOf(XiangqiColors.BambooFrameLight, XiangqiColors.BambooFrameDark)
        ),
        cornerRadius = corner
    )
    drawRoundRect(
        color = XiangqiColors.BoardOuterGroove.copy(alpha = 0.65f),
        cornerRadius = corner,
        style = Stroke(width = 1.5.dp.toPx())
    )

    val inset = 5.dp.toPx()
    val innerRect = Rect(inset, inset, size.width - inset, size.height - inset)
    val innerPath = Path().apply {
        addRoundRect(
            androidx.compose.ui.geometry.RoundRect(
                innerRect,
                CornerRadius(8.dp.toPx(), 8.dp.toPx())
            )
        )
    }

    clipPath(innerPath) {
        drawRect(
            brush = Brush.linearGradient(
                colors = listOf(XiangqiColors.BambooBoardTop, XiangqiColors.BambooBoardBottom),
                start = Offset(0f, 0f),
                end = Offset(size.width, size.height)
            ),
            topLeft = Offset(innerRect.left, innerRect.top),
            size = Size(innerRect.width, innerRect.height)
        )

        val strips = 18
        val stripW = size.width / strips
        for (i in 0 until strips) {
            val x = i * stripW
            val alpha = if (i % 2 == 0) 0.036f else 0.015f
            drawRect(
                color = Color(0xFF8C5C29).copy(alpha = alpha),
                topLeft = Offset(x, 0f),
                size = Size(stripW, size.height)
            )
            drawLine(
                color = Color(0xFF7A4C1F).copy(alpha = 0.08f),
                start = Offset(x, 0f),
                end = Offset(x, size.height),
                strokeWidth = 0.8f
            )
        }
    }

    val left = metrics.paddingX
    val right = metrics.paddingX + 8f * metrics.cellSize
    val top = metrics.paddingY
    val bottom = metrics.paddingY + 9f * metrics.cellSize
    val cell = metrics.cellSize
    val lineColor = XiangqiColors.BoardLine

    // 双层外框线
    val pad = 4.dp.toPx()
    drawRect(
        color = lineColor.copy(alpha = 0.9f),
        topLeft = Offset(left - pad, top - pad),
        size = Size((right - left) + pad * 2f, (bottom - top) + pad * 2f),
        style = Stroke(width = 2.dp.toPx())
    )

    // 10 条横线
    for (row in 0..9) {
        val y = top + row * cell
        drawLine(
            color = lineColor,
            start = Offset(left, y),
            end = Offset(right, y),
            strokeWidth = (if (row == 0 || row == 9) 1.5f else 1.05f).dp.toPx()
        )
    }

    // 9 条竖线
    val riverTop = top + 4f * cell
    val riverBottom = top + 5f * cell
    for (col in 0..8) {
        val x = left + col * cell
        if (col == 0 || col == 8) {
            drawLine(lineColor, Offset(x, top), Offset(x, bottom), strokeWidth = 1.5.dp.toPx())
        } else {
            drawLine(lineColor, Offset(x, top), Offset(x, riverTop), strokeWidth = 1.05.dp.toPx())
            drawLine(lineColor, Offset(x, riverBottom), Offset(x, bottom), strokeWidth = 1.05.dp.toPx())
        }
    }

    // 上下九宫斜线
    fun drawPalace(startRow: Int) {
        val pL = left + 3f * cell
        val pR = left + 5f * cell
        val pT = top + startRow * cell
        val pB = top + (startRow + 2) * cell
        drawLine(lineColor.copy(alpha = 0.9f), Offset(pL, pT), Offset(pR, pB), strokeWidth = 1.05.dp.toPx())
        drawLine(lineColor.copy(alpha = 0.9f), Offset(pR, pT), Offset(pL, pB), strokeWidth = 1.05.dp.toPx())
    }
    drawPalace(0)
    drawPalace(7)

    // 炮位与兵卒位折角标记
    val stars = arrayOf(
        1 to 2, 7 to 2, 1 to 7, 7 to 7,
        0 to 3, 2 to 3, 4 to 3, 6 to 3, 8 to 3,
        0 to 6, 2 to 6, 4 to 6, 6 to 6, 8 to 6
    )
    val gap = maxOf(2.8.dp.toPx(), cell * 0.085f)
    val arm = maxOf(5.dp.toPx(), cell * 0.16f)
    for ((sc, sr) in stars) {
        val cx = left + sc * cell
        val cy = top + sr * cell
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

    // 楚河 / 汉界
    val riverCenterY = top + 4.5f * cell
    riverPaint.textSize = maxOf(16.dp.toPx(), cell * 0.52f)
    val fm = riverPaint.fontMetrics
    val textBaselineY = riverCenterY - (fm.ascent + fm.descent) * 0.5f
    val leftLabel = if (flipped) "汉 界" else "楚 河"
    val rightLabel = if (flipped) "楚 河" else "汉 界"
    drawIntoCanvas { canvas ->
        canvas.nativeCanvas.drawText(leftLabel, left + 2f * cell, textBaselineY, riverPaint)
        canvas.nativeCanvas.drawText(rightLabel, left + 6f * cell, textBaselineY, riverPaint)
    }
}

private fun DrawScope.drawWoodenPiece(
    piece: Piece,
    center: Offset,
    radius: Float,
    isSelected: Boolean,
    alpha: Float,
    paint: Paint
) {
    val isRed = piece.color == PieceColor.RED
    val glyphColor = if (isRed) XiangqiColors.RedPieceText else XiangqiColors.BlackPieceText

    if (isSelected) {
        drawCircle(
            color = XiangqiColors.GoldHighlight.copy(alpha = 0.30f * alpha),
            radius = radius * 1.24f,
            center = center
        )
        drawCircle(
            color = XiangqiColors.GoldHighlight.copy(alpha = alpha),
            radius = radius * 1.09f,
            center = center,
            style = Stroke(width = 2.4.dp.toPx())
        )
    }

    // 柔和落子投影
    drawCircle(
        color = Color(0xFF472E14).copy(alpha = (if (isSelected) 0.30f else 0.22f) * alpha),
        radius = radius * 1.01f,
        center = Offset(center.x, center.y + (if (isSelected) 3.5f else 2f).dp.toPx())
    )

    // 浅米色木质渐变圆盘
    drawCircle(
        brush = Brush.radialGradient(
            colors = listOf(
                XiangqiColors.PieceWoodLight.copy(alpha = alpha),
                XiangqiColors.PieceWoodMid.copy(alpha = alpha),
                XiangqiColors.PieceWoodDark.copy(alpha = alpha)
            ),
            center = Offset(center.x - radius * 0.28f, center.y - radius * 0.28f),
            radius = radius * 1.35f
        ),
        radius = radius,
        center = center
    )

    // 外木沿与内凹细刻线环
    drawCircle(
        color = XiangqiColors.PieceRim.copy(alpha = alpha),
        radius = radius,
        center = center,
        style = Stroke(width = 1.4.dp.toPx())
    )
    drawCircle(
        color = glyphColor.copy(alpha = (if (isRed) 0.52f else 0.44f) * alpha),
        radius = radius * 0.81f,
        center = center,
        style = Stroke(width = 1.05.dp.toPx())
    )

    // 居中汉字
    paint.color = glyphColor.copy(alpha = alpha).toArgb()
    paint.textSize = radius * 1.08f
    val fm = paint.fontMetrics
    val baselineY = center.y - (fm.ascent + fm.descent) * 0.5f
    drawIntoCanvas { canvas ->
        canvas.nativeCanvas.drawText(piece.character, center.x, baselineY, paint)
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
    drawPath(p, color = color.copy(alpha = 0.9f), style = Stroke(width = 2.dp.toPx(), cap = StrokeCap.Round))
}
