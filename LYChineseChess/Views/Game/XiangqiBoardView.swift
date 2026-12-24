import SwiftUI

/// 9×10 标准浅色竹木纹中国象棋棋盘视图（人机模式便捷封装）
public struct XiangqiBoardView: View {
    @ObservedObject var viewModel: GameViewModel

    public init(viewModel: GameViewModel) {
        self.viewModel = viewModel
    }

    public var body: some View {
        XiangqiInteractiveBoard(
            board: viewModel.board,
            playerSide: viewModel.playerSide,
            selectedPosition: viewModel.selectedPosition,
            legalTargets: viewModel.legalTargets,
            lastMove: viewModel.lastMove,
            hintMove: viewModel.hintMove,
            isInteractive: viewModel.isPlayersTurn,
            onTap: { viewModel.handleTap(at: $0) },
            onSelect: { viewModel.selectPiece(at: $0) },
            onDragMove: { from, to in _ = viewModel.attemptDragMove(from: from, to: to) }
        )
    }
}

/// 9×10 标准浅色竹木纹中国象棋通用交互棋盘（供人机对战与好友切磋共用，支持点选与防误触拖拽走子）
public struct XiangqiInteractiveBoard: View {
    public let board: XiangqiBoard
    public let playerSide: PieceColor
    public let selectedPosition: BoardPosition?
    public let legalTargets: Set<BoardPosition>
    public let lastMove: ChessMove?
    public let hintMove: ChessMove?
    public let isInteractive: Bool
    public let onTap: (BoardPosition) -> Void
    public let onSelect: (BoardPosition) -> Void
    public let onDragMove: (BoardPosition, BoardPosition) -> Void

    @State private var dragOriginPos: BoardPosition?
    @State private var activeDragPos: BoardPosition?
    @State private var dragCurrentPoint: CGPoint = .zero
    @State private var dragHoverTarget: BoardPosition?

    /// 防误触位移阈值：移动超过 10pt 才进入拖拽状态，避免轻点选子时抖动误走
    private let dragThreshold: CGFloat = 10.0

    public init(
        board: XiangqiBoard,
        playerSide: PieceColor,
        selectedPosition: BoardPosition?,
        legalTargets: Set<BoardPosition>,
        lastMove: ChessMove?,
        hintMove: ChessMove? = nil,
        isInteractive: Bool,
        onTap: @escaping (BoardPosition) -> Void,
        onSelect: @escaping (BoardPosition) -> Void,
        onDragMove: @escaping (BoardPosition, BoardPosition) -> Void
    ) {
        self.board = board
        self.playerSide = playerSide
        self.selectedPosition = selectedPosition
        self.legalTargets = legalTargets
        self.lastMove = lastMove
        self.hintMove = hintMove
        self.isInteractive = isInteractive
        self.onTap = onTap
        self.onSelect = onSelect
        self.onDragMove = onDragMove
    }

    public var body: some View {
        GeometryReader { geo in
            let metrics = BoardMetrics(containerSize: geo.size)
            let flipped = (playerSide == .black)

            ZStack {
                // 1. 浅色竹木棋盘底板与标准 9×10 网格
                BambooBoardCanvas(metrics: metrics, flipped: flipped)

                // 2. 上一手起止标记框
                if let last = lastMove {
                    LastMoveCornerBrackets(
                        center: metrics.point(for: last.from, flipped: flipped),
                        size: metrics.pieceDiameter * 0.96,
                        color: XiangqiTheme.goldAccent
                    )
                    LastMoveCornerBrackets(
                        center: metrics.point(for: last.to, flipped: flipped),
                        size: metrics.pieceDiameter * 0.96,
                        color: XiangqiTheme.vermilion.opacity(0.85)
                    )
                }

                // 3. 提示走法高亮（仅人机模式提示时显示）
                if let hint = hintMove {
                    HintHighlightLayer(
                        fromPoint: metrics.point(for: hint.from, flipped: flipped),
                        toPoint: metrics.point(for: hint.to, flipped: flipped),
                        pieceDiameter: metrics.pieceDiameter
                    )
                }

                // 4. 静态棋子层
                ForEach(0..<BoardPosition.totalSquares, id: \.self) { idx in
                    if let piece = board.squares[idx] {
                        let pos = BoardPosition(index: idx)
                        let isDraggingThis = (activeDragPos == pos)
                        let isSelected = (selectedPosition == pos)
                        let point = metrics.point(for: pos, flipped: flipped)

                        XiangqiPieceView(
                            piece: piece,
                            diameter: metrics.pieceDiameter,
                            isSelected: isSelected && !isDraggingThis,
                            isLifted: false
                        )
                        .position(point)
                        .opacity(isDraggingThis ? 0.25 : 1.0)
                        .animation(.spring(response: 0.22, dampingFraction: 0.82), value: isSelected)
                    }
                }

                // 5. 合法落点提示（空位半透明圆点 + 可吃子光环）
                ForEach(Array(legalTargets), id: \.self) { target in
                    let point = metrics.point(for: target, flipped: flipped)
                    let isCapture = (board.piece(at: target) != nil)
                    let isHovered = (dragHoverTarget == target)

                    LegalTargetIndicator(
                        diameter: metrics.pieceDiameter,
                        isCapture: isCapture,
                        isHovered: isHovered
                    )
                    .position(point)
                }

                // 6. 正在拖拽中的浮起棋子（略微上移避免手指遮挡视野）
                if let dragPos = activeDragPos, let piece = board.piece(at: dragPos) {
                    XiangqiPieceView(
                        piece: piece,
                        diameter: metrics.pieceDiameter,
                        isSelected: true,
                        isLifted: true
                    )
                    .position(x: dragCurrentPoint.x, y: dragCurrentPoint.y - metrics.cellSize * 0.32)
                    .allowsHitTesting(false)
                }
            }
            .frame(width: metrics.boardWidth, height: metrics.boardHeight)
            .position(x: geo.size.width / 2, y: geo.size.height / 2)
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0, coordinateSpace: .local)
                    .onChanged { value in
                        handleGestureChanged(value: value, metrics: metrics, containerSize: geo.size)
                    }
                    .onEnded { value in
                        handleGestureEnded(value: value, metrics: metrics, containerSize: geo.size)
                    }
            )
        }
        .aspectRatio(9.35 / 10.35, contentMode: .fit)
    }

    // MARK: - 统一防误触点选与拖拽手势处理

    private func localPointInBoard(from containerPoint: CGPoint, metrics: BoardMetrics, containerSize: CGSize) -> CGPoint {
        let originX = (containerSize.width - metrics.boardWidth) * 0.5
        let originY = (containerSize.height - metrics.boardHeight) * 0.5
        return CGPoint(x: containerPoint.x - originX, y: containerPoint.y - originY)
    }

    private func handleGestureChanged(value: DragGesture.Value, metrics: BoardMetrics, containerSize: CGSize) {
        guard isInteractive else { return }
        let flipped = (playerSide == .black)
        let startBoardPt = localPointInBoard(from: value.startLocation, metrics: metrics, containerSize: containerSize)
        let currentBoardPt = localPointInBoard(from: value.location, metrics: metrics, containerSize: containerSize)

        if dragOriginPos == nil {
            dragOriginPos = metrics.nearestPosition(to: startBoardPt, flipped: flipped, maxDistanceFactor: 0.48)
        }

        let distance = hypot(value.translation.width, value.translation.height)
        if activeDragPos == nil && distance > dragThreshold {
            if let origin = dragOriginPos,
               let piece = board.piece(at: origin),
               piece.color == playerSide {
                activeDragPos = origin
                if selectedPosition != origin {
                    onSelect(origin)
                }
            }
        }

        if activeDragPos != nil {
            dragCurrentPoint = currentBoardPt
            let aimPoint = CGPoint(x: currentBoardPt.x, y: currentBoardPt.y - metrics.cellSize * 0.18)
            if let nearest = metrics.nearestPosition(to: aimPoint, flipped: flipped, maxDistanceFactor: 0.55),
               legalTargets.contains(nearest) {
                dragHoverTarget = nearest
            } else {
                dragHoverTarget = nil
            }
        }
    }

    private func handleGestureEnded(value: DragGesture.Value, metrics: BoardMetrics, containerSize: CGSize) {
        let flipped = (playerSide == .black)
        let endBoardPt = localPointInBoard(from: value.location, metrics: metrics, containerSize: containerSize)

        if let fromPos = activeDragPos {
            let aimPoint = CGPoint(x: endBoardPt.x, y: endBoardPt.y - metrics.cellSize * 0.18)
            if let dropPos = dragHoverTarget ?? metrics.nearestPosition(to: aimPoint, flipped: flipped, maxDistanceFactor: 0.55),
               legalTargets.contains(dropPos) {
                onDragMove(fromPos, dropPos)
            }
        } else if isInteractive {
            if let tappedPos = metrics.nearestPosition(to: endBoardPt, flipped: flipped, maxDistanceFactor: 0.48) {
                onTap(tappedPos)
            }
        }

        dragOriginPos = nil
        activeDragPos = nil
        dragHoverTarget = nil
    }
}

// MARK: - 棋盘几何计算器

private struct BoardMetrics {
    let boardWidth: CGFloat
    let boardHeight: CGFloat
    let cellSize: CGFloat
    let paddingX: CGFloat
    let paddingY: CGFloat
    let pieceDiameter: CGFloat

    init(containerSize: CGSize) {
        let ratio: CGFloat = 9.35 / 10.35
        let fittedWidth = min(containerSize.width, containerSize.height * ratio)
        let fittedHeight = fittedWidth / ratio
        self.boardWidth = max(1, fittedWidth)
        self.boardHeight = max(1, fittedHeight)

        // 8 个横向格距 + 两侧各 0.675 格留白（容纳边线棋子与外木框）
        self.cellSize = boardWidth / 9.35
        self.paddingX = (boardWidth - cellSize * 8.0) * 0.5
        self.paddingY = (boardHeight - cellSize * 9.0) * 0.5
        self.pieceDiameter = cellSize * 0.89
    }

    func point(for pos: BoardPosition, flipped: Bool) -> CGPoint {
        let col = flipped ? (8 - pos.file) : pos.file
        let row = flipped ? (9 - pos.rank) : pos.rank
        return CGPoint(
            x: paddingX + CGFloat(col) * cellSize,
            y: paddingY + CGFloat(row) * cellSize
        )
    }

    func nearestPosition(to boardPoint: CGPoint, flipped: Bool, maxDistanceFactor: CGFloat) -> BoardPosition? {
        let rawCol = (boardPoint.x - paddingX) / cellSize
        let rawRow = (boardPoint.y - paddingY) / cellSize
        let col = Int(rawCol.rounded())
        let row = Int(rawRow.rounded())
        guard col >= 0 && col < 9 && row >= 0 && row < 10 else { return nil }

        let center = CGPoint(x: paddingX + CGFloat(col) * cellSize, y: paddingY + CGFloat(row) * cellSize)
        let dist = hypot(boardPoint.x - center.x, boardPoint.y - center.y)
        guard dist <= cellSize * maxDistanceFactor else { return nil }

        let file = flipped ? (8 - col) : col
        let rank = flipped ? (9 - row) : row
        return BoardPosition(file: file, rank: rank)
    }
}

// MARK: - 浅色竹木纹棋盘底板与线条绘制

private struct BambooBoardCanvas: View {
    let metrics: BoardMetrics
    let flipped: Bool

    var body: some View {
        ZStack {
            // 竹木外框立体倒角与柔和投影
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [XiangqiTheme.bambooFrameLight, XiangqiTheme.bambooFrameDark],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .stroke(XiangqiTheme.boardOuterGroove.opacity(0.65), lineWidth: 1.5)
                )
                .shadow(color: Color(red: 0.38, green: 0.26, blue: 0.12).opacity(0.22), radius: 10, x: 0, y: 5)

            // 棋盘内面竹木纹理 + 9×10 标准线网 + 九宫斜线 + 炮/兵星位 + 楚河汉界
            Canvas { context, size in
                let innerRect = CGRect(x: 5, y: 5, width: size.width - 10, height: size.height - 10)
                let innerPath = Path(roundedRect: innerRect, cornerRadius: 8)
                context.fill(
                    innerPath,
                    with: .linearGradient(
                        Gradient(colors: [XiangqiTheme.bambooBoardTop, XiangqiTheme.bambooBoardBottom]),
                        startPoint: CGPoint(x: 0, y: 0),
                        endPoint: CGPoint(x: size.width, y: size.height)
                    )
                )

                // 柔和纵向竹木纹肌理
                var clippedContext = context
                clippedContext.clip(to: innerPath)
                let stripCount = 18
                let stripW = size.width / CGFloat(stripCount)
                for i in 0..<stripCount {
                    let x = CGFloat(i) * stripW
                    let shade = (i % 2 == 0) ? 0.035 : 0.015
                    let stripRect = CGRect(x: x, y: 0, width: stripW, height: size.height)
                    clippedContext.fill(Path(stripRect), with: .color(Color(red: 0.55, green: 0.36, blue: 0.16).opacity(shade)))

                    var grain = Path()
                    grain.move(to: CGPoint(x: x, y: 0))
                    grain.addLine(to: CGPoint(x: x, y: size.height))
                    clippedContext.stroke(grain, with: .color(Color(red: 0.48, green: 0.30, blue: 0.12).opacity(0.08)), lineWidth: 0.7)
                }

                let left = metrics.paddingX
                let right = metrics.paddingX + 8.0 * metrics.cellSize
                let top = metrics.paddingY
                let bottom = metrics.paddingY + 9.0 * metrics.cellSize
                let cell = metrics.cellSize
                let lineColor = XiangqiTheme.boardLineColor

                // 棋盘双层外框线
                let outerFrame = CGRect(
                    x: left - 4,
                    y: top - 4,
                    width: (right - left) + 8,
                    height: (bottom - top) + 8
                )
                context.stroke(Path(outerFrame), with: .color(lineColor.opacity(0.9)), lineWidth: 2.0)

                // 10 条横线
                for row in 0..<10 {
                    let y = top + CGFloat(row) * cell
                    var hLine = Path()
                    hLine.move(to: CGPoint(x: left, y: y))
                    hLine.addLine(to: CGPoint(x: right, y: y))
                    let strokeW: CGFloat = (row == 0 || row == 9) ? 1.5 : 1.05
                    context.stroke(hLine, with: .color(lineColor), lineWidth: strokeW)
                }

                // 9 条竖线（两侧边线贯通，中间 7 条在楚河汉界断开）
                let riverTopY = top + 4.0 * cell
                let riverBottomY = top + 5.0 * cell
                for col in 0..<9 {
                    let x = left + CGFloat(col) * cell
                    if col == 0 || col == 8 {
                        var vLine = Path()
                        vLine.move(to: CGPoint(x: x, y: top))
                        vLine.addLine(to: CGPoint(x: x, y: bottom))
                        context.stroke(vLine, with: .color(lineColor), lineWidth: 1.5)
                    } else {
                        var upper = Path()
                        upper.move(to: CGPoint(x: x, y: top))
                        upper.addLine(to: CGPoint(x: x, y: riverTopY))
                        context.stroke(upper, with: .color(lineColor), lineWidth: 1.05)

                        var lower = Path()
                        lower.move(to: CGPoint(x: x, y: riverBottomY))
                        lower.addLine(to: CGPoint(x: x, y: bottom))
                        context.stroke(lower, with: .color(lineColor), lineWidth: 1.05)
                    }
                }

                // 上下九宫格斜线
                func drawPalaceDiagonals(startRow: Int) {
                    let pLeft = left + 3.0 * cell
                    let pRight = left + 5.0 * cell
                    let pTop = top + CGFloat(startRow) * cell
                    let pBottom = top + CGFloat(startRow + 2) * cell

                    var d1 = Path()
                    d1.move(to: CGPoint(x: pLeft, y: pTop))
                    d1.addLine(to: CGPoint(x: pRight, y: pBottom))
                    context.stroke(d1, with: .color(lineColor.opacity(0.9)), lineWidth: 1.05)

                    var d2 = Path()
                    d2.move(to: CGPoint(x: pRight, y: pTop))
                    d2.addLine(to: CGPoint(x: pLeft, y: pBottom))
                    context.stroke(d2, with: .color(lineColor.opacity(0.9)), lineWidth: 1.05)
                }
                drawPalaceDiagonals(startRow: 0)
                drawPalaceDiagonals(startRow: 7)

                // 炮位与兵/卒位星位折角标记
                func drawPositionMark(col: Int, row: Int) {
                    let cx = left + CGFloat(col) * cell
                    let cy = top + CGFloat(row) * cell
                    let gap: CGFloat = max(2.8, cell * 0.085)
                    let arm: CGFloat = max(5.0, cell * 0.16)

                    func drawCorner(dx: CGFloat, dy: CGFloat) {
                        var p = Path()
                        p.move(to: CGPoint(x: cx + dx * (gap + arm), y: cy + dy * gap))
                        p.addLine(to: CGPoint(x: cx + dx * gap, y: cy + dy * gap))
                        p.addLine(to: CGPoint(x: cx + dx * gap, y: cy + dy * (gap + arm)))
                        context.stroke(p, with: .color(lineColor.opacity(0.82)), lineWidth: 1.0)
                    }

                    if col > 0 {
                        drawCorner(dx: -1, dy: -1)
                        drawCorner(dx: -1, dy: 1)
                    }
                    if col < 8 {
                        drawCorner(dx: 1, dy: -1)
                        drawCorner(dx: 1, dy: 1)
                    }
                }

                let starPositions: [(Int, Int)] = [
                    (1, 2), (7, 2), (1, 7), (7, 7),
                    (0, 3), (2, 3), (4, 3), (6, 3), (8, 3),
                    (0, 6), (2, 6), (4, 6), (6, 6), (8, 6)
                ]
                for (c, r) in starPositions {
                    drawPositionMark(col: c, row: r)
                }
            }

            // 「楚河」「汉界」书法国风字体
            let riverCenterY = metrics.paddingY + 4.5 * metrics.cellSize
            let leftText = flipped ? "汉界" : "楚河"
            let rightText = flipped ? "楚河" : "汉界"
            let fontSize = max(16, metrics.cellSize * 0.52)

            Text(leftText)
                .font(XiangqiTheme.riverFont(size: fontSize))
                .foregroundStyle(XiangqiTheme.boardLineColor.opacity(0.86))
                .tracking(3)
                .position(x: metrics.paddingX + 2.0 * metrics.cellSize, y: riverCenterY)

            Text(rightText)
                .font(XiangqiTheme.riverFont(size: fontSize))
                .foregroundStyle(XiangqiTheme.boardLineColor.opacity(0.86))
                .tracking(3)
                .position(x: metrics.paddingX + 6.0 * metrics.cellSize, y: riverCenterY)
        }
    }
}

// MARK: - 圆润微立体浅米色木质棋子

public struct XiangqiPieceView: View {
    public let piece: Piece
    public let diameter: CGFloat
    public let isSelected: Bool
    public let isLifted: Bool

    public var body: some View {
        let isRed = (piece.color == .red)
        let glyphColor = isRed ? XiangqiTheme.redPieceText : XiangqiTheme.blackPieceText

        ZStack {
            // 选中金色光圈
            if isSelected {
                Circle()
                    .fill(XiangqiTheme.goldHighlight.opacity(0.32))
                    .frame(width: diameter * 1.24, height: diameter * 1.24)
                    .blur(radius: 3)

                Circle()
                    .stroke(XiangqiTheme.goldHighlight, lineWidth: 2.4)
                    .frame(width: diameter * 1.09, height: diameter * 1.09)
            }

            // 木质棋子主体（浅米色柔和微立体渐变）
            Circle()
                .fill(
                    RadialGradient(
                        colors: [
                            XiangqiTheme.pieceWoodLight,
                            Color(red: 0.949, green: 0.875, blue: 0.729),
                            XiangqiTheme.pieceWoodDark
                        ],
                        center: .init(x: 0.34, y: 0.28),
                        startRadius: diameter * 0.06,
                        endRadius: diameter * 0.65
                    )
                )
                .frame(width: diameter, height: diameter)
                .overlay(
                    Circle()
                        .stroke(XiangqiTheme.pieceRim, lineWidth: 1.4)
                )
                .overlay(
                    // 经典内凹刻线环
                    Circle()
                        .inset(by: diameter * 0.095)
                        .stroke(glyphColor.opacity(isRed ? 0.52 : 0.44), lineWidth: 1.05)
                )
                .shadow(
                    color: Color(red: 0.28, green: 0.18, blue: 0.08).opacity(isLifted ? 0.38 : (isSelected ? 0.32 : 0.24)),
                    radius: isLifted ? 8 : (isSelected ? 5 : 2.5),
                    x: 0,
                    y: isLifted ? 6 : (isSelected ? 3.5 : 2)
                )

            // 棋子汉字
            Text(piece.character)
                .font(XiangqiTheme.pieceFont(size: diameter * 0.54))
                .foregroundStyle(glyphColor)
                .minimumScaleFactor(0.75)
                .offset(y: -0.5)
        }
        .scaleEffect(isLifted ? 1.15 : (isSelected ? 1.07 : 1.0))
    }
}

// MARK: - 交互高亮辅助图层

private struct LegalTargetIndicator: View {
    let diameter: CGFloat
    let isCapture: Bool
    let isHovered: Bool

    var body: some View {
        if isCapture {
            // 可吃子目标：清晰高亮外环
            Circle()
                .stroke(
                    isHovered ? XiangqiTheme.vermilion : XiangqiTheme.goldHighlight,
                    lineWidth: isHovered ? 3.4 : 2.6
                )
                .background(
                    Circle().fill((isHovered ? XiangqiTheme.vermilion : XiangqiTheme.goldHighlight).opacity(0.16))
                )
                .frame(width: diameter * 1.06, height: diameter * 1.06)
        } else {
            // 空位合法落点：清晰半透明圆点
            Circle()
                .fill(isHovered ? XiangqiTheme.goldAccent.opacity(0.9) : XiangqiTheme.goldAccent.opacity(0.72))
                .frame(width: diameter * (isHovered ? 0.42 : 0.32), height: diameter * (isHovered ? 0.42 : 0.32))
                .overlay(
                    Circle()
                        .stroke(Color.white.opacity(0.65), lineWidth: 1)
                )
                .shadow(color: XiangqiTheme.goldAccent.opacity(0.35), radius: 2, x: 0, y: 1)
        }
    }
}

private struct LastMoveCornerBrackets: View {
    let center: CGPoint
    let size: CGFloat
    let color: Color

    var body: some View {
        Canvas { context, canvasSize in
            let arm = canvasSize.width * 0.24
            let inset: CGFloat = 1.5
            let w = canvasSize.width
            let h = canvasSize.height
            var path = Path()

            // 左上
            path.move(to: CGPoint(x: inset, y: inset + arm))
            path.addLine(to: CGPoint(x: inset, y: inset))
            path.addLine(to: CGPoint(x: inset + arm, y: inset))
            // 右上
            path.move(to: CGPoint(x: w - inset - arm, y: inset))
            path.addLine(to: CGPoint(x: w - inset, y: inset))
            path.addLine(to: CGPoint(x: w - inset, y: inset + arm))
            // 左下
            path.move(to: CGPoint(x: inset, y: h - inset - arm))
            path.addLine(to: CGPoint(x: inset, y: h - inset))
            path.addLine(to: CGPoint(x: inset + arm, y: h - inset))
            // 右下
            path.move(to: CGPoint(x: w - inset - arm, y: h - inset))
            path.addLine(to: CGPoint(x: w - inset, y: h - inset))
            path.addLine(to: CGPoint(x: w - inset, y: h - inset - arm))

            context.stroke(path, with: .color(color.opacity(0.9)), style: StrokeStyle(lineWidth: 2.0, lineCap: .round, lineJoin: .round))
        }
        .frame(width: size, height: size)
        .position(center)
        .allowsHitTesting(false)
    }
}

private struct HintHighlightLayer: View {
    let fromPoint: CGPoint
    let toPoint: CGPoint
    let pieceDiameter: CGFloat

    var body: some View {
        ZStack {
            // 虚线引导路径
            Path { path in
                path.move(to: fromPoint)
                path.addLine(to: toPoint)
            }
            .stroke(
                XiangqiTheme.jadeGreen.opacity(0.75),
                style: StrokeStyle(lineWidth: 2.6, lineCap: .round, dash: [6, 5])
            )

            Circle()
                .stroke(XiangqiTheme.jadeGreen, lineWidth: 2.6)
                .frame(width: pieceDiameter * 1.08, height: pieceDiameter * 1.08)
                .position(fromPoint)

            Circle()
                .fill(XiangqiTheme.jadeGreen.opacity(0.24))
                .overlay(
                    Circle().stroke(XiangqiTheme.jadeGreen, lineWidth: 2.4)
                )
                .frame(width: pieceDiameter * 0.72, height: pieceDiameter * 0.72)
                .position(toPoint)
        }
        .allowsHitTesting(false)
    }
}
