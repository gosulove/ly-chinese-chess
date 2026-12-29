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
    @State private var captureStartDate: Date?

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

            TimelineView(.animation(paused: captureEffect == nil)) { timeline in
                let captureElapsed: Double = {
                    guard captureEffect != nil, let start = captureStartDate else { return 0.52 }
                    return min(0.52, max(0.0, timeline.date.timeIntervalSince(start)))
                }()

                // 0.09s 落子吃子瞬间棋盘微震（±2.2pt）
                let shakeOffset: CGSize = {
                    guard captureEffect != nil, captureElapsed >= 0.14, captureElapsed < 0.23 else {
                        return .zero
                    }
                    let u = (captureElapsed - 0.14) / 0.09
                    let amp = 2.2 * (1.0 - u)
                    return CGSize(
                        width: amp * sin(u * 28.0),
                        height: amp * cos(u * 34.0)
                    )
                }()

                ZStack {
                    // 1. 浅色雕花竹木棋盘底图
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
                            let isAnimatingAttacker = (captureEffect?.position == pos && captureElapsed < 0.255)
                            if !isAnimatingAttacker {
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

                    // 6. 吃子 0.52s 强化动效层（攻方放大拍下回弹 + 被吃子弹开旋转退场 + 双层金色冲击波 + 12 碎光 + 放大「吃」字悬停）
                    if let effect = captureEffect {
                        CaptureEffectOverlayView(
                            event: effect,
                            fromPoint: metrics.point(for: effect.fromPosition, flipped: flipped),
                            toPoint: metrics.point(for: effect.position, flipped: flipped),
                            cellSize: metrics.cellSize,
                            pieceDiameter: metrics.pieceDiameter,
                            elapsed: captureElapsed
                        )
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
                .offset(x: shakeOffset.width, y: shakeOffset.height)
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
        }
        .aspectRatio(BoardMetrics.boardAspectRatio, contentMode: .fit)
        .onAppear {
            if captureEffect != nil {
                captureStartDate = Date()
            }
        }
        .onChange(of: captureEffect?.id) { _, newId in
            captureStartDate = (newId != nil) ? Date() : nil
        }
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

// MARK: - 标准等距 9×10 雕花竹木棋盘几何计算器（精确对齐浅色 board_bamboo 671×754 交叉点，河界与常规行严格等高）

private struct BoardMetrics {
    let boardWidth: CGFloat
    let boardHeight: CGFloat
    let gridLeft: CGFloat
    let gridTop: CGFloat
    let cellWidth: CGFloat
    let cellHeight: CGFloat
    let cellSize: CGFloat
    let pieceDiameter: CGFloat

    /// 新浅色雕花竹木底图 board_bamboo.png 精确宽高比（671 × 754）
    static let boardAspectRatio: CGFloat = 671.0 / 754.0
    /// 底图 9×10 标准刻线区域的归一化四边内边距（相邻行与河界垂直间距完全相等）
    static let gridLeftFrac: CGFloat = 60.0 / 671.0
    static let gridRightFrac: CGFloat = 610.0 / 671.0
    static let gridTopFrac: CGFloat = 63.0 / 754.0
    static let gridBottomFrac: CGFloat = 688.0 / 754.0

    init(containerSize: CGSize) {
        let ratio = Self.boardAspectRatio
        let fittedWidth = min(containerSize.width, containerSize.height * ratio)
        let fittedHeight = fittedWidth / ratio
        self.boardWidth = max(1, fittedWidth)
        self.boardHeight = max(1, fittedHeight)

        let left = boardWidth * Self.gridLeftFrac
        let right = boardWidth * Self.gridRightFrac
        let top = boardHeight * Self.gridTopFrac
        let bottom = boardHeight * Self.gridBottomFrac

        self.gridLeft = left
        self.gridTop = top
        self.cellWidth = (right - left) / 8.0
        self.cellHeight = (bottom - top) / 9.0
        self.cellSize = min(cellWidth, cellHeight)
        // 棋子直径与格子同比例放大，中心精准落于交叉点且不越界
        self.pieceDiameter = cellSize * 0.94
    }

    func xForDisplayCol(_ col: Int) -> CGFloat {
        gridLeft + CGFloat(col) * cellWidth
    }

    func yForDisplayRow(_ row: Int) -> CGFloat {
        gridTop + CGFloat(row) * cellHeight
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
        let col = Int(((boardPoint.x - gridLeft) / cellWidth).rounded())
        let row = Int(((boardPoint.y - gridTop) / cellHeight).rounded())
        guard (0..<9).contains(col), (0..<10).contains(row) else { return nil }

        let dist = hypot(boardPoint.x - xForDisplayCol(col), boardPoint.y - yForDisplayRow(row))
        guard dist <= cellSize * maxDistanceFactor else { return nil }

        let file = flipped ? (8 - col) : col
        let rank = flipped ? (9 - row) : row
        return BoardPosition(file: file, rank: rank)
    }
}

// MARK: - 浅色雕花竹木棋盘底图视图（board_bamboo）

private struct BambooBoardCanvas: View {
    let metrics: BoardMetrics
    let flipped: Bool

    var body: some View {
        Image("board_bamboo")
            .resizable()
            .interpolation(.high)
            .frame(width: metrics.boardWidth, height: metrics.boardHeight)
            .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .stroke(XiangqiTheme.boardOuterGroove.opacity(0.35), lineWidth: 0.9)
            )
            .shadow(color: Color(red: 0.36, green: 0.24, blue: 0.10).opacity(0.22), radius: 9, x: 0, y: 4)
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

// MARK: - 0.52s 强化吃子动效（攻方 1.28x 放大拍下回弹 + 被吃子弹开旋转退场 + 双层金色冲击波 + 12 碎光 + 放大「吃」字悬停 0.25s）

private struct CaptureEffectOverlayView: View {
    let event: CaptureEffectEvent
    let fromPoint: CGPoint
    let toPoint: CGPoint
    let cellSize: CGFloat
    let pieceDiameter: CGFloat
    let elapsed: Double

    private let sparkleAngles: [Double] = [
        12, 42, 74, 102, 134, 165, 195, 226, 256, 286, 316, 346
    ]

    var body: some View {
        let t = min(0.52, max(0.0, elapsed))

        // 1. 冲击波与碎光（t = 0.14s 撞击后扩散至 0.50s）
        let impactRaw = max(0.0, min(1.0, (t - 0.14) / 0.36))
        let impactEase = 1.0 - pow(1.0 - impactRaw, 2.0)
        let innerWaveRaw = max(0.0, min(1.0, (t - 0.18) / 0.30))
        let innerWaveEase = 1.0 - pow(1.0 - innerWaveRaw, 2.0)

        // 2. 被吃棋子受击退场（0.14s 前留在目标格，撞击后向斜上方弹开、旋转 ~32°、缩小至 0.4x 淡出）
        let victimRaw = max(0.0, min(1.0, (t - 0.14) / 0.30))
        let victimEase = 1.0 - pow(1.0 - victimRaw, 2.0)
        let victimAlpha = (t < 0.14) ? 1.0 : max(0.0, 0.95 * pow(1.0 - victimRaw, 1.3))
        let victimScale: CGFloat = (t < 0.14) ? 1.0 : CGFloat(1.0 - 0.60 * victimEase)
        let victimRot = (t < 0.14) ? 0.0 : (32.0 * victimEase)
        let victimDx: CGFloat = (t < 0.14) ? 0.0 : (pieceDiameter * CGFloat(0.48 * victimEase))
        let victimDy: CGFloat = (t < 0.14) ? 0.0 : (-pieceDiameter * CGFloat(0.38 * victimEase + sin(victimRaw * .pi) * 0.18))

        // 3. 攻方棋子「放大拍下 + 弹性回弹」（0.00~0.14s 抬高放大至 1.28x 飞抵目标，0.14~0.15s 砸落 1.0x，0.15~0.25s 回弹 1.0 -> 1.08 -> 1.0）
        let showAnimatedAttacker = (t < 0.255)
        let attackerPos: CGPoint = {
            if t < 0.14 {
                let u = t / 0.14
                let eu = CGFloat(1.0 - pow(1.0 - u, 2.0))
                let arcLift = cellSize * CGFloat(sin(u * .pi) * 0.42)
                return CGPoint(
                    x: fromPoint.x + (toPoint.x - fromPoint.x) * eu,
                    y: fromPoint.y + (toPoint.y - fromPoint.y) * eu - arcLift
                )
            }
            return toPoint
        }()

        let attackerLiftFactor: CGFloat = {
            if t < 0.14 {
                return CGFloat(sin((t / 0.14) * .pi))
            }
            return 0.0
        }()

        let attackerScale: CGFloat = {
            if t < 0.11 {
                let u = t / 0.11
                return CGFloat(1.0 + 0.28 * sin(u * .pi * 0.5))
            } else if t < 0.15 {
                let u = (t - 0.11) / 0.04
                return CGFloat(1.28 - 0.28 * u)
            } else if t < 0.25 {
                let v = (t - 0.15) / 0.10
                return CGFloat(1.0 + 0.08 * sin(v * .pi))
            }
            return 1.0
        }()

        // 4. 放大 40% 朱红毛笔「吃」字（1.45x -> 1.0x 悬停 0.25s 后上浮淡出）
        let showStamp = (t >= 0.14)
        let stampScale: CGFloat = {
            if t < 0.20 {
                let u = max(0.0, (t - 0.14) / 0.06)
                return CGFloat(1.45 - 0.45 * u)
            } else if t < 0.45 {
                return 1.0
            } else {
                let u = min(1.0, (t - 0.45) / 0.07)
                return CGFloat(1.0 + 0.08 * u)
            }
        }()
        let stampAlpha: Double = {
            if t < 0.14 { return 0.0 }
            if t < 0.18 { return min(1.0, 0.35 + ((t - 0.14) / 0.04) * 0.65) }
            if t < 0.45 { return 1.0 }
            let u = min(1.0, (t - 0.45) / 0.07)
            return max(0.0, 1.0 - u)
        }()
        let stampOffsetY: CGFloat = {
            if t < 0.45 {
                return -pieceDiameter * 0.46
            }
            let u = min(1.0, (t - 0.45) / 0.07)
            return -pieceDiameter * CGFloat(0.46 + 0.42 * u)
        }()

        ZStack {
            // A. 目标格双层金色冲击波 + 中心光晕 + 12 颗微光粒子（撞击后触发）
            if t >= 0.14 {
                ZStack {
                    // 外层金色冲击波
                    Circle()
                        .stroke(
                            RadialGradient(
                                colors: [XiangqiTheme.goldHighlight, XiangqiTheme.goldAccent.opacity(0.55)],
                                center: .center,
                                startRadius: pieceDiameter * 0.18,
                                endRadius: pieceDiameter * 1.15
                            ),
                            lineWidth: CGFloat(4.0 - 3.2 * impactRaw)
                        )
                        .frame(
                            width: pieceDiameter * CGFloat(0.55 + 1.80 * impactEase),
                            height: pieceDiameter * CGFloat(0.55 + 1.80 * impactEase)
                        )
                        .opacity(0.95 * (1.0 - impactRaw))

                    // 内层错峰金色冲击波
                    if t >= 0.18 {
                        Circle()
                            .stroke(
                                XiangqiTheme.goldHighlight.opacity(0.90),
                                lineWidth: CGFloat(3.0 - 2.4 * innerWaveRaw)
                            )
                            .frame(
                                width: pieceDiameter * CGFloat(0.48 + 1.30 * innerWaveEase),
                                height: pieceDiameter * CGFloat(0.48 + 1.30 * innerWaveEase)
                            )
                            .opacity(0.85 * (1.0 - innerWaveRaw))
                    }

                    // 落点瞬时金色光晕
                    Circle()
                        .fill(XiangqiTheme.goldHighlight.opacity(0.48 * pow(1.0 - impactRaw, 1.5)))
                        .frame(
                            width: pieceDiameter * CGFloat(0.65 + 0.90 * impactEase),
                            height: pieceDiameter * CGFloat(0.65 + 0.90 * impactEase)
                        )
                        .blur(radius: 4)

                    // 12 颗细碎金色微光粒子
                    ForEach(0..<sparkleAngles.count, id: \.self) { idx in
                        let rad = sparkleAngles[idx] * .pi / 180.0
                        let maxDist = (idx % 3 == 0) ? 1.18 : ((idx % 2 == 0) ? 0.98 : 0.84)
                        let dist = pieceDiameter * CGFloat(0.26 + (maxDist - 0.26) * impactEase)
                        let pSize = CGFloat((idx % 2 == 0 ? 6.2 : 4.8) * (1.0 - 0.55 * impactRaw))
                        Circle()
                            .fill(idx % 2 == 0 ? XiangqiTheme.goldHighlight : Color(red: 1.0, green: 0.96, blue: 0.80))
                            .frame(width: max(1.8, pSize), height: max(1.8, pSize))
                            .offset(x: CGFloat(cos(rad)) * dist, y: CGFloat(sin(rad)) * dist)
                            .opacity(0.96 * (1.0 - impactRaw))
                    }
                }
                .position(toPoint)
            }

            // B. 被吃棋子受击弹开、旋转、缩小并淡出退场
            if victimAlpha > 0.01 {
                XiangqiPieceView(
                    piece: event.capturedPiece,
                    diameter: pieceDiameter,
                    isSelected: false,
                    isLifted: false
                )
                .rotationEffect(.degrees(victimRot))
                .scaleEffect(victimScale)
                .position(x: toPoint.x + victimDx, y: toPoint.y + victimDy)
                .opacity(victimAlpha)
            }

            // C. 攻方棋子抬高放大至 1.28x 砸落回弹（阴影同步偏移柔化）
            if showAnimatedAttacker {
                ZStack {
                    Ellipse()
                        .fill(
                            RadialGradient(
                                colors: [
                                    Color(red: 0.22, green: 0.13, blue: 0.04).opacity(Double(0.32 - 0.10 * attackerLiftFactor)),
                                    Color(red: 0.22, green: 0.13, blue: 0.04).opacity(0.0)
                                ],
                                center: .center,
                                startRadius: pieceDiameter * 0.10,
                                endRadius: pieceDiameter * (0.54 + 0.14 * attackerLiftFactor)
                            )
                        )
                        .frame(
                            width: pieceDiameter * (1.04 + 0.24 * attackerLiftFactor),
                            height: pieceDiameter * (0.90 + 0.20 * attackerLiftFactor)
                        )
                        .offset(
                            x: 1.2 + 4.5 * attackerLiftFactor,
                            y: 2.8 + 11.0 * attackerLiftFactor
                        )

                    Image(event.attackerPiece.assetName)
                        .resizable()
                        .interpolation(.high)
                        .aspectRatio(contentMode: .fit)
                        .frame(width: pieceDiameter, height: pieceDiameter)
                        .scaleEffect(attackerScale)
                }
                .position(attackerPos)
            }

            // D. 放大 40% 的朱红色毛笔「吃」字（1.45x -> 1.0x 悬停 0.25s 后上浮淡出）
            if showStamp && stampAlpha > 0.01 {
                ZStack {
                    Text("吃")
                        .font(XiangqiTheme.pieceFont(size: pieceDiameter * 1.02))
                        .foregroundStyle(XiangqiTheme.paperBackground.opacity(0.95))
                        .offset(x: 1.8, y: 1.8)
                    Text("吃")
                        .font(XiangqiTheme.pieceFont(size: pieceDiameter * 1.02))
                        .foregroundStyle(XiangqiTheme.paperBackground.opacity(0.90))
                        .offset(x: -1.4, y: -1.4)
                    Text("吃")
                        .font(XiangqiTheme.pieceFont(size: pieceDiameter * 1.02))
                        .foregroundStyle(XiangqiTheme.vermilion)
                        .shadow(color: XiangqiTheme.goldHighlight.opacity(0.65), radius: 6, x: 0, y: 1)
                }
                .scaleEffect(stampScale)
                .position(x: toPoint.x, y: toPoint.y + stampOffsetY)
                .opacity(stampAlpha)
            }
        }
        .allowsHitTesting(false)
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
