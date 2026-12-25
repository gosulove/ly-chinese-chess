package com.leongyutrading.lychinesechess.ui.components

import android.content.res.Resources
import android.graphics.BitmapFactory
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
import kotlin.math.abs
import kotlin.math.cos
import kotlin.math.hypot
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

            // 6. 吃子瞬间 0.32s 利落动效层（冲击波 + 细碎微光 + 被吃子倾斜退场 + 「吃」字浮现）
            if (captureEffect != null && captureProgress.value < 0.995f) {
                val center = metrics.point(captureEffect.position, flipped)
                drawCaptureEffect(
                    event = captureEffect,
                    capturedBitmap = assets.pieces[captureEffect.capturedPiece.drawableName],
                    center = center,
                    pieceRadius = metrics.pieceRadius,
                    progress = captureProgress.value,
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

private class BoardGeom(canvasWidth: Float, canvasHeight: Float) {
    val boardWidth: Float
    val boardHeight: Float
    val originX: Float
    val originY: Float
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

        cellSize = fittedW * CELL_WIDTH_FRAC
        pieceRadius = cellSize * 0.48f
    }

    fun xForDisplayCol(col: Int): Float = originX + COL_FRACS[col.coerceIn(0, 8)] * boardWidth

    fun yForDisplayRow(row: Int): Float = originY + ROW_FRACS[row.coerceIn(0, 9)] * boardHeight

    fun point(pos: BoardPos, flipped: Boolean): Offset {
        val col = if (flipped) 8 - pos.col else pos.col
        val row = if (flipped) 9 - pos.row else pos.row
        return Offset(xForDisplayCol(col), yForDisplayRow(row))
    }

    fun nearestPos(pt: Offset, flipped: Boolean, maxDistFactor: Float): BoardPos? {
        var bestCol = -1
        var bestRow = -1
        var bestDist = Float.MAX_VALUE
        val threshold = cellSize * maxDistFactor

        for (col in 0..8) {
            val cx = xForDisplayCol(col)
            val dx = pt.x - cx
            if (abs(dx) > threshold) continue
            for (row in 0..9) {
                val cy = yForDisplayRow(row)
                val d = hypot(dx, pt.y - cy)
                if (d < bestDist) {
                    bestDist = d
                    bestCol = col
                    bestRow = row
                }
            }
        }
        if (bestCol < 0 || bestRow < 0 || bestDist > threshold) return null

        val actualCol = if (flipped) 8 - bestCol else bestCol
        val actualRow = if (flipped) 9 - bestRow else bestRow
        return BoardPos(row = actualRow, col = actualCol)
    }

    companion object {
        const val BOARD_ASPECT_RATIO = 672f / 790f
        val COL_FRACS = floatArrayOf(
            0.089286f, 0.191964f, 0.294643f, 0.395833f, 0.498512f,
            0.601190f, 0.702381f, 0.805060f, 0.907738f
        )
        val ROW_FRACS = floatArrayOf(
            0.081013f, 0.169620f, 0.256962f, 0.345570f, 0.432911f,
            0.564557f, 0.651899f, 0.740506f, 0.827848f, 0.915190f
        )
        const val CELL_WIDTH_FRAC = (0.907738f - 0.089286f) / 8f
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
 * 0.32s 利落吃子动效：金色冲击波扩散环 + 8 颗细碎微光 + 被吃子倾斜淡出退场 + 朱红毛笔「吃」字浮现
 */
private fun DrawScope.drawCaptureEffect(
    event: CaptureEffectEvent,
    capturedBitmap: ImageBitmap?,
    center: Offset,
    pieceRadius: Float,
    progress: Float,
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
