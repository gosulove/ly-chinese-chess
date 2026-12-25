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
        .aspectRatio(BoardMetrics.boardAspectRatio, contentMode: .fit)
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

// MARK: - 高清雕花竹木棋盘几何计算器（精确对齐 board_bamboo 9×10 刻线交点与宽河界无遮挡区）

private struct BoardMetrics {
    let boardWidth: CGFloat
    let boardHeight: CGFloat
    let cellSize: CGFloat
    let pieceDiameter: CGFloat

    /// board_bamboo.png 精确宽高比（672 × 790）
    static let boardAspectRatio: CGFloat = 672.0 / 790.0
    /// 9 条竖线与 10 条横线在 board_bamboo.png 中的归一化精确坐标
    static let colFracs: [CGFloat] = [
        0.089286, 0.191964, 0.294643, 0.395833, 0.498512,
        0.601190, 0.702381, 0.805060, 0.907738
    ]
    static let rowFracs: [CGFloat] = [
        0.081013, 0.169620, 0.256962, 0.345570, 0.432911,
        0.564557, 0.651899, 0.740506, 0.827848, 0.915190
    ]
    static let cellWidthFrac: CGFloat = (0.907738 - 0.089286) / 8.0

    init(containerSize: CGSize) {
        let ratio = Self.boardAspectRatio
        let fittedWidth = min(containerSize.width, containerSize.height * ratio)
        let fittedHeight = fittedWidth / ratio
        self.boardWidth = max(1, fittedWidth)
        self.boardHeight = max(1, fittedHeight)

        self.cellSize = boardWidth * Self.cellWidthFrac
        // 同比放大高清实木棋子，单手点选顺手且与楚河汉界留出洁净间距
        self.pieceDiameter = cellSize * 0.96
    }

    func xForDisplayCol(_ col: Int) -> CGFloat {
        Self.colFracs[max(0, min(8, col))] * boardWidth
    }

    func yForDisplayRow(_ row: Int) -> CGFloat {
        Self.rowFracs[max(0, min(9, row))] * boardHeight
    }

    func point(for pos: BoardPosition, flipped: Bool) -> CGPoint {
        let col = flipped ? (8 - pos.file) : pos.file
        let row = flipped ? (9 - pos.rank) : pos.rank
        return CGPoint(
            x: xForDisplayCol(col),
            y: yForDisplayRow(row)
        )
    }

    func nearestPosition(to boardPoint: CGPoint, flipped: Bool, maxDistanceFactor: CGFloat) -> BoardPosition? {
        var bestCol = -1
        var bestRow = -1
        var bestDist = CGFloat.greatestFiniteMagnitude

        for col in 0..<9 {
            let cx = xForDisplayCol(col)
            let dx = boardPoint.x - cx
            if abs(dx) > cellSize * maxDistanceFactor { continue }
            for row in 0..<10 {
                let cy = yForDisplayRow(row)
                let d = hypot(dx, boardPoint.y - cy)
                if d < bestDist {
                    bestDist = d
                    bestCol = col
                    bestRow = row
                }
            }
        }
        guard bestCol >= 0, bestRow >= 0, bestDist <= cellSize * maxDistanceFactor else { return nil }

        let file = flipped ? (8 - bestCol) : bestCol
        let rank = flipped ? (9 - bestRow) : bestRow
        return BoardPosition(file: file, rank: rank)
    }
}

// MARK: - 雕花竹木棋盘底图视图（board_bamboo）

private struct BambooBoardCanvas: View {
    let metrics: BoardMetrics
    let flipped: Bool

    var body: some View {
        Image("board_bamboo")
            .resizable()
            .interpolation(.high)
            .aspectRatio(contentMode: .fill)
            .frame(width: metrics.boardWidth, height: metrics.boardHeight)
            .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .stroke(XiangqiTheme.boardOuterGroove.opacity(0.45), lineWidth: 1.0)
            )
            .shadow(color: Color(red: 0.36, green: 0.24, blue: 0.10).opacity(0.24), radius: 10, x: 0, y: 5)
    }
}

// MARK: - 高清 2.5D 实木棋子视图（导入切图 + 选中金色高亮环 + 柔和底部投影）

public struct XiangqiPieceView: View {
    public let piece: Piece
    public let diameter: CGFloat
    public let isSelected: Bool
    public let isLifted: Bool

    public var body: some View {
        let liftOffset: CGFloat = isLifted ? -3.5 : (isSelected ? -2.0 : 0.0)

        ZStack {
            // 1. 选中状态金色发光外环
            if isSelected {
                Circle()
                    .fill(XiangqiTheme.goldHighlight.opacity(0.42))
                    .frame(width: diameter * 1.24, height: diameter * 1.24)
                    .blur(radius: 3.5)
                    .offset(y: liftOffset)

                Circle()
                    .stroke(XiangqiTheme.goldHighlight, lineWidth: 2.6)
                    .frame(width: diameter * 1.08, height: diameter * 1.08)
                    .offset(y: liftOffset)
            }

            // 2. 棋盘底部柔和投射阴影
            Ellipse()
                .fill(
                    RadialGradient(
                        colors: [
                            Color(red: 0.22, green: 0.13, blue: 0.04).opacity(isLifted ? 0.38 : (isSelected ? 0.40 : 0.32)),
                            Color(red: 0.22, green: 0.13, blue: 0.04).opacity(0.0)
                        ],
                        center: .center,
                        startRadius: diameter * 0.10,
                        endRadius: diameter * 0.54
                    )
                )
                .frame(width: diameter * 1.04, height: diameter * 0.90)
                .offset(
                    x: isLifted ? 2.5 : 1.2,
                    y: isLifted ? 7.0 : (isSelected ? 4.8 : 2.8)
                )

            // 3. 高清 2.5D 实木棋子切图
            Image(piece.assetName)
                .resizable()
                .interpolation(.high)
                .aspectRatio(contentMode: .fit)
                .frame(width: diameter, height: diameter)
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
