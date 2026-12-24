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
            captureEffect: viewModel.activeCaptureEffect,
            isInteractive: viewModel.isPlayersTurn,
            onTap: { viewModel.handleTap(at: $0) },
            onSelect: { viewModel.selectPiece(at: $0) },
            onDragMove: { from, to in _ = viewModel.attemptDragMove(from: from, to: to) }
        )
    }
}

/// 9×10 放大版浅色竹木纹中国象棋通用交互棋盘（高清 2.5D 立体实木棋子 + 0.32s 利落吃子动效 + 防误触拖拽）
public struct XiangqiInteractiveBoard: View {
    public let board: XiangqiBoard
    public let playerSide: PieceColor
    public let selectedPosition: BoardPosition?
    public let legalTargets: Set<BoardPosition>
    public let lastMove: ChessMove?
    public let hintMove: ChessMove?
    public let captureEffect: CaptureEffectEvent?
    public let isInteractive: Bool
    public let onTap: (BoardPosition) -> Void
    public let onSelect: (BoardPosition) -> Void
    public let onDragMove: (BoardPosition, BoardPosition) -> Void

    @State private var dragOriginPos: BoardPosition?
    @State private var activeDragPos: BoardPosition?
    @State private var dragCurrentPoint: CGPoint = .zero
    @State private var dragHoverTarget: BoardPosition?

    /// 防误触位移阈值：移动超过 10pt 才进入拖拽状态
    private let dragThreshold: CGFloat = 10.0

    public init(
        board: XiangqiBoard,
        playerSide: PieceColor,
        selectedPosition: BoardPosition?,
        legalTargets: Set<BoardPosition>,
        lastMove: ChessMove?,
        hintMove: ChessMove? = nil,
        captureEffect: CaptureEffectEvent? = nil,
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
        self.captureEffect = captureEffect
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
                // 1. 浅色竹木棋盘底板、标准 9×10 线网与清晰无遮挡河界
                BambooBoardCanvas(metrics: metrics, flipped: flipped)

                // 2. 上一手起止标记框
                if let last = lastMove {
                    LastMoveCornerBrackets(
                        center: metrics.point(for: last.from, flipped: flipped),
                        size: metrics.pieceDiameter * 0.98,
                        color: XiangqiTheme.goldAccent
                    )
                    LastMoveCornerBrackets(
                        center: metrics.point(for: last.to, flipped: flipped),
                        size: metrics.pieceDiameter * 0.98,
                        color: XiangqiTheme.vermilion.opacity(0.88)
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

                // 4. 高清 2.5D 立体实木棋子层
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

                // 6. 吃子瞬间 0.32s 利落动效层（冲击波 + 碎光 + 被吃子退场 + 「吃」字浮现）
                if let effect = captureEffect {
                    CaptureEffectOverlayView(
                        event: effect,
                        center: metrics.point(for: effect.position, flipped: flipped),
                        pieceDiameter: metrics.pieceDiameter
                    )
                    .id(effect.id)
                }

                // 7. 正在拖拽中的浮起 2.5D 棋子（略微上移避免手指遮挡视野）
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
        .aspectRatio(9.06 / 10.48, contentMode: .fit)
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
            dragOriginPos = metrics.nearestPosition(to: startBoardPt, flipped: flipped, maxDistanceFactor: 0.49)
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
            if let nearest = metrics.nearestPosition(to: aimPoint, flipped: flipped, maxDistanceFactor: 0.56),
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
            if let dropPos = dragHoverTarget ?? metrics.nearestPosition(to: aimPoint, flipped: flipped, maxDistanceFactor: 0.56),
               legalTargets.contains(dropPos) {
                onDragMove(fromPos, dropPos)
            }
        } else if isInteractive {
            if let tappedPos = metrics.nearestPosition(to: endBoardPt, flipped: flipped, maxDistanceFactor: 0.49) {
                onTap(tappedPos)
            }
        }

        dragOriginPos = nil
        activeDragPos = nil
        dragHoverTarget = nil
    }
}

// MARK: - 放大版棋盘几何计算器（宽河界槽设计，确保过河兵/卒绝不遮挡楚河汉界）

private struct BoardMetrics {
    let boardWidth: CGFloat
    let boardHeight: CGFloat
    let cellSize: CGFloat
    let riverHeight: CGFloat
    let paddingX: CGFloat
    let paddingY: CGFloat
    let pieceDiameter: CGFloat

    static let widthUnits: CGFloat = 9.06     // 8 格 + 两侧紧凑 0.53 格留白，最大化横向占比
    static let riverUnits: CGFloat = 1.38     // 略加宽河界槽，彻底隔开第 4/5 行 2.5D 棋子与文字
    static let heightUnits: CGFloat = 10.48   // 8 格 + 1.38 河界 + 上下 0.55 格留白

    init(containerSize: CGSize) {
        let ratio = Self.widthUnits / Self.heightUnits
        let fittedWidth = min(containerSize.width, containerSize.height * ratio)
        let fittedHeight = fittedWidth / ratio
        self.boardWidth = max(1, fittedWidth)
        self.boardHeight = max(1, fittedHeight)

        self.cellSize = boardWidth / Self.widthUnits
        self.riverHeight = cellSize * Self.riverUnits
        self.paddingX = (boardWidth - cellSize * 8.0) * 0.5
        self.paddingY = (boardHeight - (cellSize * 8.0 + riverHeight)) * 0.5
        self.pieceDiameter = cellSize * 0.94
    }

    func yForDisplayRow(_ row: Int) -> CGFloat {
        if row <= 4 {
            return paddingY + CGFloat(row) * cellSize
        } else {
            return paddingY + CGFloat(row - 1) * cellSize + riverHeight
        }
    }

    var riverTopY: CGFloat { yForDisplayRow(4) }
    var riverBottomY: CGFloat { yForDisplayRow(5) }
    /// 考虑第 4 行棋子底部 2.5D 厚度略向下延伸，河界文字中心微调偏下 0.03 格，视觉绝对居中不压字
    var riverTextCenterY: CGFloat { (riverTopY + riverBottomY) * 0.5 + cellSize * 0.03 }

    func point(for pos: BoardPosition, flipped: Bool) -> CGPoint {
        let col = flipped ? (8 - pos.file) : pos.file
        let row = flipped ? (9 - pos.rank) : pos.rank
        return CGPoint(
            x: paddingX + CGFloat(col) * cellSize,
            y: yForDisplayRow(row)
        )
    }

    func nearestPosition(to boardPoint: CGPoint, flipped: Bool, maxDistanceFactor: CGFloat) -> BoardPosition? {
        let col = Int(((boardPoint.x - paddingX) / cellSize).rounded())
        guard col >= 0 && col < 9 else { return nil }

        // 遍历 10 行查找最近交点，兼容加宽河界槽的精确点击/拖拽判定
        var bestRow = -1
        var bestDist = CGFloat.greatestFiniteMagnitude
        let cx = paddingX + CGFloat(col) * cellSize
        for row in 0..<10 {
            let cy = yForDisplayRow(row)
            let d = hypot(boardPoint.x - cx, boardPoint.y - cy)
            if d < bestDist {
                bestDist = d
                bestRow = row
            }
        }
        guard bestRow >= 0 && bestDist <= cellSize * maxDistanceFactor else { return nil }

        let file = flipped ? (8 - col) : col
        let rank = flipped ? (9 - bestRow) : bestRow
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
            RoundedRectangle(cornerRadius: 11, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [XiangqiTheme.bambooFrameLight, XiangqiTheme.bambooFrameDark],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                        .stroke(XiangqiTheme.boardOuterGroove.opacity(0.68), lineWidth: 1.5)
                )
                .shadow(color: Color(red: 0.36, green: 0.24, blue: 0.10).opacity(0.24), radius: 10, x: 0, y: 5)

            // 棋盘内面竹木纹理 + 9×10 标准线网 + 九宫斜线 + 炮/兵星位
            Canvas { context, size in
                let innerRect = CGRect(x: 4, y: 4, width: size.width - 8, height: size.height - 8)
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
                    let shade = (i % 2 == 0) ? 0.036 : 0.015
                    let stripRect = CGRect(x: x, y: 0, width: stripW, height: size.height)
                    clippedContext.fill(Path(stripRect), with: .color(Color(red: 0.55, green: 0.36, blue: 0.16).opacity(shade)))

                    var grain = Path()
                    grain.move(to: CGPoint(x: x, y: 0))
                    grain.addLine(to: CGPoint(x: x, y: size.height))
                    clippedContext.stroke(grain, with: .color(Color(red: 0.48, green: 0.30, blue: 0.12).opacity(0.08)), lineWidth: 0.7)
                }

                let left = metrics.paddingX
                let right = metrics.paddingX + 8.0 * metrics.cellSize
                let top = metrics.yForDisplayRow(0)
                let bottom = metrics.yForDisplayRow(9)
                let cell = metrics.cellSize
                let lineColor = XiangqiTheme.boardLineColor

                // 棋盘双层外框线
                let outerFrame = CGRect(
                    x: left - 3.5,
                    y: top - 3.5,
                    width: (right - left) + 7,
                    height: (bottom - top) + 7
                )
                context.stroke(Path(outerFrame), with: .color(lineColor.opacity(0.9)), lineWidth: 2.0)

                // 10 条横线
                for row in 0..<10 {
                    let y = metrics.yForDisplayRow(row)
                    var hLine = Path()
                    hLine.move(to: CGPoint(x: left, y: y))
                    hLine.addLine(to: CGPoint(x: right, y: y))
                    let strokeW: CGFloat = (row == 0 || row == 9) ? 1.55 : 1.05
                    context.stroke(hLine, with: .color(lineColor), lineWidth: strokeW)
                }

                // 9 条竖线（两侧边线贯通，中间 7 条在楚河汉界断开）
                let riverTopY = metrics.riverTopY
                let riverBottomY = metrics.riverBottomY
                for col in 0..<9 {
                    let x = left + CGFloat(col) * cell
                    if col == 0 || col == 8 {
                        var vLine = Path()
                        vLine.move(to: CGPoint(x: x, y: top))
                        vLine.addLine(to: CGPoint(x: x, y: bottom))
                        context.stroke(vLine, with: .color(lineColor), lineWidth: 1.55)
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
                    let pTop = metrics.yForDisplayRow(startRow)
                    let pBottom = metrics.yForDisplayRow(startRow + 2)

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
                    let cy = metrics.yForDisplayRow(row)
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

            // 「楚河」「汉界」书法国风字体（居中落在加宽河界无遮挡区，过河兵/卒绝不压字）
            let leftText = flipped ? "汉界" : "楚河"
            let rightText = flipped ? "楚河" : "汉界"
            let fontSize = max(14, metrics.cellSize * 0.39)

            Text(leftText)
                .font(XiangqiTheme.riverFont(size: fontSize))
                .foregroundStyle(XiangqiTheme.boardLineColor.opacity(0.84))
                .tracking(3.5)
                .position(x: metrics.paddingX + 2.0 * metrics.cellSize, y: metrics.riverTextCenterY)

            Text(rightText)
                .font(XiangqiTheme.riverFont(size: fontSize))
                .foregroundStyle(XiangqiTheme.boardLineColor.opacity(0.84))
                .tracking(3.5)
                .position(x: metrics.paddingX + 6.0 * metrics.cellSize, y: metrics.riverTextCenterY)
        }
    }
}

// MARK: - 高清 2.5D 立体实木棋子（圆柱实木厚度 + 倒角木纹 + 左上高光弧边 + 阴刻凹陷漆字）

public struct XiangqiPieceView: View {
    public let piece: Piece
    public let diameter: CGFloat
    public let isSelected: Bool
    public let isLifted: Bool

    public var body: some View {
        let isRed = (piece.color == .red)
        let glyphColor = isRed
            ? Color(red: 0.678, green: 0.122, blue: 0.090)   // 朱红漆色
            : Color(red: 0.090, green: 0.082, blue: 0.075)   // 曜石墨黑
        let thickness = diameter * 0.11
        let liftOffset: CGFloat = isLifted ? -3.5 : (isSelected ? -2.0 : 0.0)

        ZStack {
            // 1. 选中状态金色发光外环
            if isSelected {
                Circle()
                    .fill(XiangqiTheme.goldHighlight.opacity(0.36))
                    .frame(width: diameter * 1.24, height: diameter * 1.24)
                    .blur(radius: 3.5)
                    .offset(y: thickness * 0.35 + liftOffset)

                Circle()
                    .stroke(XiangqiTheme.goldHighlight, lineWidth: 2.5)
                    .frame(width: diameter * 1.09, height: diameter * 1.09)
                    .offset(y: thickness * 0.25 + liftOffset)
            }

            // 2. 棋盘底部柔和投射阴影（体现 2.5D 实体厚度与悬浮感）
            Ellipse()
                .fill(
                    RadialGradient(
                        colors: [
                            Color(red: 0.24, green: 0.15, blue: 0.05).opacity(isLifted ? 0.34 : (isSelected ? 0.38 : 0.34)),
                            Color(red: 0.24, green: 0.15, blue: 0.05).opacity(0.0)
                        ],
                        center: .center,
                        startRadius: diameter * 0.12,
                        endRadius: diameter * 0.56
                    )
                )
                .frame(width: diameter * 1.08, height: diameter * 0.94)
                .offset(
                    x: isLifted ? 2.5 : 1.2,
                    y: thickness + (isLifted ? 7.5 : (isSelected ? 5.2 : 3.2))
                )

            // 3. 厚重圆柱体木质侧壁（榉木/红木立体侧边）
            Circle()
                .fill(
                    LinearGradient(
                        colors: [
                            Color(red: 0.855, green: 0.694, blue: 0.467), // 左受光榉木
                            Color(red: 0.725, green: 0.533, blue: 0.310), // 中部温润木色
                            Color(red: 0.533, green: 0.365, blue: 0.192)  // 右暗部红木阴影
                        ],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                )
                .frame(width: diameter, height: diameter)
                .overlay(
                    Circle()
                        .stroke(Color(red: 0.420, green: 0.275, blue: 0.137).opacity(0.85), lineWidth: 1.0)
                )
                .offset(y: thickness + liftOffset)

            // 4. 棋子顶面（倒角边缘 + 顶面细微木纹 + 左上高光弧边）
            ZStack {
                // 外倒角斜面环
                Circle()
                    .fill(
                        LinearGradient(
                            colors: [
                                Color(red: 0.988, green: 0.941, blue: 0.835),
                                Color(red: 0.859, green: 0.710, blue: 0.494),
                                Color(red: 0.714, green: 0.537, blue: 0.325)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: diameter, height: diameter)

                // 顶面温润实木基底
                Circle()
                    .fill(
                        RadialGradient(
                            colors: [
                                Color(red: 0.992, green: 0.957, blue: 0.875),
                                Color(red: 0.957, green: 0.886, blue: 0.745),
                                Color(red: 0.878, green: 0.753, blue: 0.557)
                            ],
                            center: .init(x: 0.32, y: 0.26),
                            startRadius: diameter * 0.05,
                            endRadius: diameter * 0.62
                        )
                    )
                    .frame(width: diameter * 0.93, height: diameter * 0.93)

                // 顶面细微实木年轮纹路
                Canvas { context, size in
                    let grainColor = Color(red: 0.56, green: 0.38, blue: 0.18).opacity(0.065)
                    for i in 0..<7 {
                        let y = size.height * (0.16 + CGFloat(i) * 0.115)
                        var path = Path()
                        path.move(to: CGPoint(x: 0, y: y))
                        path.addQuadCurve(
                            to: CGPoint(x: size.width, y: y + (i % 2 == 0 ? 1.8 : -1.5)),
                            control: CGPoint(x: size.width * 0.5, y: y + (i % 2 == 0 ? -2.2 : 2.2))
                        )
                        context.stroke(path, with: .color(grainColor), lineWidth: 0.9)
                    }
                }
                .frame(width: diameter * 0.92, height: diameter * 0.92)
                .clipShape(Circle())

                // 顶部左上侧细腻高光弧边（Specular Highlight）
                Circle()
                    .trim(from: 0.54, to: 0.84)
                    .stroke(
                        LinearGradient(
                            colors: [
                                Color.white.opacity(0.0),
                                Color.white.opacity(0.76),
                                Color.white.opacity(0.18)
                            ],
                            startPoint: .leading,
                            endPoint: .trailing
                        ),
                        style: StrokeStyle(lineWidth: max(1.4, diameter * 0.042), lineCap: .round)
                    )
                    .frame(width: diameter * 0.92, height: diameter * 0.92)

                // 阴刻内凹双圈（右下受光高光 + 主刻槽环）
                Circle()
                    .stroke(Color.white.opacity(0.52), lineWidth: 1.0)
                    .frame(width: diameter * 0.79, height: diameter * 0.79)
                    .offset(x: 0.6, y: 0.7)

                Circle()
                    .stroke(glyphColor.opacity(isRed ? 0.62 : 0.52), lineWidth: 1.2)
                    .frame(width: diameter * 0.79, height: diameter * 0.79)

                // 阴刻凹陷加粗漆字（浅色底边反光 + 深色内槽 + 锐利主漆字）
                let fontSize = diameter * 0.56
                Text(piece.character)
                    .font(XiangqiTheme.pieceFont(size: fontSize))
                    .foregroundStyle(Color(red: 1.0, green: 0.976, blue: 0.910).opacity(0.72))
                    .offset(x: 0.7, y: 0.9)

                Text(piece.character)
                    .font(XiangqiTheme.pieceFont(size: fontSize))
                    .foregroundStyle(Color.black.opacity(isRed ? 0.24 : 0.32))
                    .offset(x: -0.45, y: -0.55)

                Text(piece.character)
                    .font(XiangqiTheme.pieceFont(size: fontSize))
                    .foregroundStyle(glyphColor)
                    .minimumScaleFactor(0.75)
                    .offset(y: -0.3)
            }
            .overlay(
                Circle()
                    .stroke(Color(red: 0.588, green: 0.427, blue: 0.239).opacity(0.72), lineWidth: 0.9)
                    .frame(width: diameter, height: diameter)
            )
            .offset(y: liftOffset)
        }
        .scaleEffect(isLifted ? 1.13 : (isSelected ? 1.06 : 1.0))
    }
}

// MARK: - 0.32s 利落吃子动效（金色冲击波 + 碎光 + 被吃子倾斜淡出 + 朱红「吃」字浮现）

private struct CaptureEffectOverlayView: View {
    let event: CaptureEffectEvent
    let center: CGPoint
    let pieceDiameter: CGFloat

    @State private var animated = false

    private let sparkleAngles: [Double] = [18, 62, 108, 152, 198, 242, 288, 332]

    var body: some View {
        ZStack {
            // 1. 柔和金色冲击波扩散环
            Circle()
                .stroke(
                    RadialGradient(
                        colors: [XiangqiTheme.goldHighlight, XiangqiTheme.goldAccent.opacity(0.5)],
                        center: .center,
                        startRadius: pieceDiameter * 0.2,
                        endRadius: pieceDiameter * 0.95
                    ),
                    lineWidth: animated ? 1.0 : 3.8
                )
                .frame(
                    width: animated ? pieceDiameter * 2.05 : pieceDiameter * 0.62,
                    height: animated ? pieceDiameter * 2.05 : pieceDiameter * 0.62
                )
                .opacity(animated ? 0.0 : 0.92)

            // 内圈金色瞬间光晕
            Circle()
                .fill(XiangqiTheme.goldHighlight.opacity(animated ? 0.0 : 0.42))
                .frame(
                    width: animated ? pieceDiameter * 1.45 : pieceDiameter * 0.72,
                    height: animated ? pieceDiameter * 1.45 : pieceDiameter * 0.72
                )
                .blur(radius: 3)

            // 细碎金色微光粒子
            ForEach(0..<sparkleAngles.count, id: \.self) { idx in
                let rad = sparkleAngles[idx] * .pi / 180.0
                let dist = animated ? pieceDiameter * (idx % 2 == 0 ? 0.98 : 0.82) : pieceDiameter * 0.28
                Circle()
                    .fill(idx % 2 == 0 ? XiangqiTheme.goldHighlight : Color(red: 1.0, green: 0.95, blue: 0.76))
                    .frame(width: animated ? 2.5 : 5.5, height: animated ? 2.5 : 5.5)
                    .offset(x: cos(rad) * dist, y: sin(rad) * dist)
                    .opacity(animated ? 0.0 : 0.95)
            }

            // 2. 被吃棋子微微倾斜、缩小并淡出退场
            XiangqiPieceView(
                piece: event.capturedPiece,
                diameter: pieceDiameter,
                isSelected: false,
                isLifted: false
            )
            .rotationEffect(.degrees(animated ? 20 : 0))
            .scaleEffect(animated ? 0.44 : 0.96)
            .offset(x: animated ? pieceDiameter * 0.22 : 0, y: animated ? -pieceDiameter * 0.14 : 0)
            .opacity(animated ? 0.0 : 0.88)

            // 3. 朱红色毛笔「吃」字残影轻飘上浮后自然消散
            ZStack {
                Text("吃")
                    .font(XiangqiTheme.pieceFont(size: pieceDiameter * 0.72))
                    .foregroundStyle(XiangqiTheme.paperBackground.opacity(0.92))
                    .offset(x: 1.2, y: 1.2)
                Text("吃")
                    .font(XiangqiTheme.pieceFont(size: pieceDiameter * 0.72))
                    .foregroundStyle(XiangqiTheme.vermilion)
                    .shadow(color: XiangqiTheme.goldHighlight.opacity(0.45), radius: 4, x: 0, y: 1)
            }
            .scaleEffect(animated ? 1.16 : 0.72)
            .offset(y: animated ? -pieceDiameter * 0.88 : -pieceDiameter * 0.22)
            .opacity(animated ? 0.0 : 0.98)
        }
        .position(center)
        .allowsHitTesting(false)
        .onAppear {
            withAnimation(.easeOut(duration: 0.32)) {
                animated = true
            }
        }
    }
}

// MARK: - 交互高亮辅助图层

private struct LegalTargetIndicator: View {
    let diameter: CGFloat
    let isCapture: Bool
    let isHovered: Bool

    var body: some View {
        if isCapture {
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
            Circle()
                .fill(isHovered ? XiangqiTheme.goldAccent.opacity(0.9) : XiangqiTheme.goldAccent.opacity(0.75))
                .frame(width: diameter * (isHovered ? 0.40 : 0.30), height: diameter * (isHovered ? 0.40 : 0.30))
                .overlay(
                    Circle()
                        .stroke(Color.white.opacity(0.68), lineWidth: 1)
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

            path.move(to: CGPoint(x: inset, y: inset + arm))
            path.addLine(to: CGPoint(x: inset, y: inset))
            path.addLine(to: CGPoint(x: inset + arm, y: inset))

            path.move(to: CGPoint(x: w - inset - arm, y: inset))
            path.addLine(to: CGPoint(x: w - inset, y: inset))
            path.addLine(to: CGPoint(x: w - inset, y: inset + arm))

            path.move(to: CGPoint(x: inset, y: h - inset - arm))
            path.addLine(to: CGPoint(x: inset, y: h - inset))
            path.addLine(to: CGPoint(x: inset + arm, y: h - inset))

            path.move(to: CGPoint(x: w - inset - arm, y: h - inset))
            path.addLine(to: CGPoint(x: w - inset, y: h - inset))
            path.addLine(to: CGPoint(x: w - inset, y: h - inset - arm))

            context.stroke(path, with: .color(color.opacity(0.92)), style: StrokeStyle(lineWidth: 2.1, lineCap: .round, lineJoin: .round))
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
