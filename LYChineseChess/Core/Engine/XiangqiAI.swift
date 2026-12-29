import Foundation

/// AI 搜索结果（含推荐着法、搜索深度、耗时与局面分值）
public struct AISearchResult: Sendable, Equatable {
    public let move: ChessMove
    public let score: Int
    public let depth: Int
    public let nodesVisited: Int
    public let elapsedSeconds: Double
    public let usedOpeningBook: Bool
}

/// 纯 Swift 四档中国象棋 AI 引擎
/// 迭代加深 + 时间控制 + 128K 置换表 + 静态搜索（含解将延伸）+ 空着裁剪（NMP）+ PVS/LMR + 杀手/历史启发 + 开局库
public final class XiangqiAI: Sendable {
    private static let infinityScore = 100_000
    private static let mateScore = 50_000
    private static let ttSize = 131_072
    private static let ttMask = ttSize - 1
    private static let maxPly = 64

    public init() {}

    /// 异步计算指定难度下 AI 的最佳走法（运行在后台线程，绝不阻塞主线程 UI）
    public func findBestMove(
        for board: XiangqiBoard,
        difficulty: AIDifficulty,
        onProgress: (@Sendable (Int, Double) -> Void)? = nil
    ) async -> AISearchResult? {
        await Task.detached(priority: .userInitiated) {
            let worker = SearchWorker(difficulty: difficulty, isHint: false, onProgress: onProgress)
            return worker.search(initialBoard: board)
        }.value
    }

    /// 异步计算玩家“提示”推荐走法（复用高级战术评估与快速搜索，无随机失误）
    public func computeHint(for board: XiangqiBoard) async -> AISearchResult? {
        await Task.detached(priority: .userInitiated) {
            let worker = SearchWorker(difficulty: .hard, isHint: true, onProgress: nil)
            return worker.search(initialBoard: board)
        }.value
    }

    // MARK: - 内部单次搜索上下文（非共享可变状态，天然线程安全）

    private final class SearchWorker {
        private enum TTFlag: UInt8 {
            case exact = 0
            case lowerBound = 1
            case upperBound = 2
        }

        private struct TTEntry {
            var key: UInt64 = 0
            var depth: Int16 = -1
            var score: Int32 = 0
            var flag: TTFlag = .exact
            var bestMoveKey: Int32 = -1
        }

        private let difficulty: AIDifficulty
        private let isHint: Bool
        private let evalProfile: EvaluationProfile
        private let maxDepth: Int
        private let maxQuiescenceDepth: Int
        private let softTimeBudgetSeconds: Double
        private let hardTimeBudgetSeconds: Double
        private let openingBookMaxPly: Int
        private let useNullMove: Bool
        private let usePVS: Bool
        private let useLMR: Bool
        private let onProgress: (@Sendable (Int, Double) -> Void)?

        private var tt: [TTEntry]
        private var killers: [[Int]]
        private var historyTable: [Int] // 14 * 90
        private var startTime: CFAbsoluteTime = 0
        private var nodesVisited: Int = 0
        private var timeUp: Bool = false

        init(
            difficulty: AIDifficulty,
            isHint: Bool,
            onProgress: (@Sendable (Int, Double) -> Void)?
        ) {
            self.difficulty = difficulty
            self.isHint = isHint
            self.onProgress = onProgress

            if isHint {
                self.evalProfile = .fullTactical
                self.maxDepth = 6
                self.maxQuiescenceDepth = 6
                self.softTimeBudgetSeconds = 0.55
                self.hardTimeBudgetSeconds = 0.75
                self.openingBookMaxPly = 8
                self.useNullMove = true
                self.usePVS = true
                self.useLMR = true
            } else {
                switch difficulty {
                case .easy:
                    self.evalProfile = .materialOnly
                    self.maxDepth = 2
                    self.maxQuiescenceDepth = 0
                    self.softTimeBudgetSeconds = 0.20
                    self.hardTimeBudgetSeconds = 0.25
                    self.openingBookMaxPly = 0
                    self.useNullMove = false
                    self.usePVS = false
                    self.useLMR = false
                case .medium:
                    self.evalProfile = .materialAndPST
                    self.maxDepth = 4
                    self.maxQuiescenceDepth = 4
                    self.softTimeBudgetSeconds = 0.50
                    self.hardTimeBudgetSeconds = 0.65
                    self.openingBookMaxPly = 6
                    self.useNullMove = false
                    self.usePVS = false
                    self.useLMR = false
                case .hard:
                    self.evalProfile = .fullTactical
                    self.maxDepth = 9
                    self.maxQuiescenceDepth = 8
                    self.softTimeBudgetSeconds = 1.50
                    self.hardTimeBudgetSeconds = 2.00
                    self.openingBookMaxPly = 10
                    self.useNullMove = true
                    self.usePVS = true
                    self.useLMR = true
                case .master:
                    self.evalProfile = .fullTactical
                    self.maxDepth = 12
                    self.maxQuiescenceDepth = 10
                    self.softTimeBudgetSeconds = 2.65
                    self.hardTimeBudgetSeconds = 3.45
                    self.openingBookMaxPly = 14
                    self.useNullMove = true
                    self.usePVS = true
                    self.useLMR = true
                }
            }

            self.tt = Array(repeating: TTEntry(), count: XiangqiAI.ttSize)
            self.killers = Array(repeating: [-1, -1], count: XiangqiAI.maxPly)
            self.historyTable = Array(repeating: 0, count: 14 * BoardPosition.totalSquares)
        }

        private var isStrictBestTier: Bool {
            isHint || difficulty == .hard || difficulty == .master
        }

        func search(initialBoard: XiangqiBoard) -> AISearchResult? {
            startTime = CFAbsoluteTimeGetCurrent()
            nodesVisited = 0
            timeUp = false

            let rootLegalMoves = XiangqiRules.generateLegalMoves(for: initialBoard.sideToMove, in: initialBoard)
            guard !rootLegalMoves.isEmpty else { return nil }

            // 唯一合法着法无需深度搜索
            if rootLegalMoves.count == 1 {
                let elapsed = CFAbsoluteTimeGetCurrent() - startTime
                return AISearchResult(
                    move: rootLegalMoves[0],
                    score: 0,
                    depth: 1,
                    nodesVisited: 1,
                    elapsedSeconds: elapsed,
                    usedOpeningBook: false
                )
            }

            // 1. 开局库查询（初级关闭，中级 6 半回合，高级 10 半回合，大师 14 半回合）
            if openingBookMaxPly > 0,
               let bookMove = OpeningBook.shared.lookup(
                   for: initialBoard,
                   maxPly: openingBookMaxPly,
                   preferTop: isStrictBestTier
               ) {
                let elapsed = CFAbsoluteTimeGetCurrent() - startTime
                return AISearchResult(
                    move: bookMove,
                    score: XiangqiEvaluator.evaluate(board: initialBoard, profile: evalProfile),
                    depth: 1,
                    nodesVisited: 1,
                    elapsedSeconds: elapsed,
                    usedOpeningBook: true
                )
            }

            var board = initialBoard
            var completedDepth = 0
            var rankedMoves: [(move: ChessMove, score: Int)] = rootLegalMoves.map { ($0, 0) }
            var bestScoreSoFar = 0

            // 2. 迭代加深搜索 + Aspiration Window（高级/大师动态加深，常达 8~10 层）
            for depth in 1...maxDepth {
                let elapsedBefore = CFAbsoluteTimeGetCurrent() - startTime
                if depth > 1 {
                    if Task.isCancelled || elapsedBefore >= hardTimeBudgetSeconds {
                        break
                    }
                    // 软时间控制：若已消耗超过 62% 软时间预算，避免进入几乎不可能完成的下一层
                    if depth >= 3 && elapsedBefore >= softTimeBudgetSeconds * 0.62 {
                        break
                    }
                }

                let orderedMoves: [ChessMove]
                if depth == 1 {
                    orderedMoves = orderMoves(rootLegalMoves, in: board, ttMoveKey: -1, ply: 0)
                } else {
                    orderedMoves = rankedMoves.map(\.move)
                }

                var alpha = -XiangqiAI.infinityScore
                var beta = XiangqiAI.infinityScore
                let useAspiration = isStrictBestTier && depth >= 4 && abs(bestScoreSoFar) < XiangqiAI.mateScore - 500
                if useAspiration {
                    alpha = bestScoreSoFar - 75
                    beta = bestScoreSoFar + 75
                }

                var iterationResult = searchRoot(
                    board: &board,
                    orderedMoves: orderedMoves,
                    depth: depth,
                    alpha: alpha,
                    beta: beta
                )

                // Aspiration Window 溢出时放宽至全窗口重搜，保证精确无误判
                if useAspiration && !iterationResult.aborted && !iterationResult.scores.isEmpty {
                    let topScore = iterationResult.scores[0].score
                    if topScore <= alpha || topScore >= beta {
                        iterationResult = searchRoot(
                            board: &board,
                            orderedMoves: orderedMoves,
                            depth: depth,
                            alpha: -XiangqiAI.infinityScore,
                            beta: XiangqiAI.infinityScore
                        )
                    }
                }

                if !iterationResult.aborted && !iterationResult.scores.isEmpty {
                    rankedMoves = iterationResult.scores
                    bestScoreSoFar = rankedMoves[0].score
                    completedDepth = depth

                    let elapsedNow = CFAbsoluteTimeGetCurrent() - startTime
                    if depth >= 2 && elapsedNow >= 0.12 {
                        onProgress?(completedDepth, elapsedNow)
                    }

                    // 已找到必杀着法，提前结束搜索
                    if abs(bestScoreSoFar) >= XiangqiAI.mateScore - 200 {
                        break
                    }
                } else {
                    break
                }
            }

            // 3. 按难度档位选择最终落子
            let chosen = selectMoveFromCandidates(rankedMoves)
            let elapsed = CFAbsoluteTimeGetCurrent() - startTime
            return AISearchResult(
                move: chosen.move,
                score: chosen.score,
                depth: max(1, completedDepth),
                nodesVisited: nodesVisited,
                elapsedSeconds: elapsed,
                usedOpeningBook: false
            )
        }

        private func searchRoot(
            board: inout XiangqiBoard,
            orderedMoves: [ChessMove],
            depth: Int,
            alpha initialAlpha: Int,
            beta: Int
        ) -> (scores: [(move: ChessMove, score: Int)], aborted: Bool) {
            var currentScores: [(move: ChessMove, score: Int)] = []
            currentScores.reserveCapacity(orderedMoves.count)

            var alpha = initialAlpha

            for (index, move) in orderedMoves.enumerated() {
                board.makeMove(move)
                let score: Int
                if index == 0 || !isStrictBestTier {
                    // 初级/中级需要多个候选着法的准确分值以支持候选池采样，使用全窗口
                    score = -alphaBeta(
                        board: &board,
                        depth: depth - 1,
                        alpha: -beta,
                        beta: -alpha,
                        ply: 1,
                        allowNullMove: true
                    )
                } else {
                    // 高级/大师/提示使用主要变例搜索（PVS）显著加速剪枝
                    var s = -alphaBeta(
                        board: &board,
                        depth: depth - 1,
                        alpha: -alpha - 1,
                        beta: -alpha,
                        ply: 1,
                        allowNullMove: true
                    )
                    if s > alpha && s < beta && !timeUp {
                        s = -alphaBeta(
                            board: &board,
                            depth: depth - 1,
                            alpha: -beta,
                            beta: -alpha,
                            ply: 1,
                            allowNullMove: true
                        )
                    }
                    score = s
                }
                board.unmakeLastMove()

                if timeUp && depth > 1 {
                    return (currentScores, true)
                }

                currentScores.append((move, score))
                if score > alpha && isStrictBestTier {
                    alpha = score
                    if alpha >= beta {
                        break
                    }
                }
            }

            currentScores.sort { $0.score > $1.score }
            return (currentScores, false)
        }

        private func selectMoveFromCandidates(
            _ ranked: [(move: ChessMove, score: Int)]
        ) -> (move: ChessMove, score: Int) {
            guard !ranked.isEmpty else {
                fatalError("selectMoveFromCandidates called with empty candidates")
            }
            if isStrictBestTier || ranked.count == 1 {
                // 高级/大师与提示：0 随机失误，严格选取最高分
                return ranked[0]
            }

            // 过滤掉会直接触发长将违规判负或立即被杀的候选着法（若存在其它安全走法）
            let safeRanked = ranked.filter { $0.score > -XiangqiAI.mateScore + 500 }
            let effectiveRanked = safeRanked.isEmpty ? ranked : safeRanked

            switch difficulty {
            case .easy:
                let topCount = min(5, effectiveRanked.count)
                let pool = Array(effectiveRanked.prefix(topCount))
                let blunderRoll = Double.random(in: 0..<1)
                if blunderRoll < 0.20 && pool.count >= 3 {
                    return pool[Int.random(in: 2..<pool.count)]
                }
                let weights = [45, 25, 15, 10, 5]
                let usedWeights = Array(weights.prefix(pool.count))
                let sum = usedWeights.reduce(0, +)
                var roll = Int.random(in: 0..<sum)
                for (i, w) in usedWeights.enumerated() {
                    roll -= w
                    if roll < 0 {
                        return pool[i]
                    }
                }
                return pool[0]

            case .medium:
                if effectiveRanked.count >= 2 && (effectiveRanked[0].score - effectiveRanked[1].score) <= 120 {
                    return Bool.random() ? effectiveRanked[0] : effectiveRanked[1]
                }
                return effectiveRanked[0]

            case .hard, .master:
                return effectiveRanked[0]
            }
        }

        // MARK: - Alpha-Beta 主搜索（含置换表、空着裁剪、将军延伸、PVS 与 LMR）

        private func alphaBeta(
            board: inout XiangqiBoard,
            depth: Int,
            alpha initialAlpha: Int,
            beta: Int,
            ply: Int,
            allowNullMove: Bool
        ) -> Int {
            nodesVisited += 1
            if (nodesVisited & 1023) == 0 && shouldStop() {
                timeUp = true
                return 0
            }

            // 搜索树内重复局面检测：严禁 AI 劣势时刷长将逃败，长将方直接按判负重罚
            if ply > 0 && board.currentPositionRepetitionCount() >= 2 {
                if let violator = XiangqiRules.perpetualCheckLoser(in: board, minOccurrences: 2) {
                    return (violator == board.sideToMove)
                        ? (-XiangqiAI.mateScore + ply + 50)
                        : (XiangqiAI.mateScore - ply - 50)
                }
                return -20
            }

            if ply >= XiangqiAI.maxPly - 1 {
                return XiangqiEvaluator.evaluate(board: board, profile: evalProfile)
            }

            var alpha = initialAlpha
            let originalAlpha = initialAlpha
            let isPVNode = (beta - alpha) > 1

            // 1. 置换表查询
            let ttIdx = Int(board.zobristHash & UInt64(XiangqiAI.ttMask))
            let ttEntry = tt[ttIdx]
            var ttMoveKey = -1
            if ttEntry.key == board.zobristHash && ttEntry.depth >= 0 {
                ttMoveKey = Int(ttEntry.bestMoveKey)
                if !isPVNode && Int(ttEntry.depth) >= depth {
                    let cachedScore = restoreMateScore(Int(ttEntry.score), ply: ply)
                    switch ttEntry.flag {
                    case .exact:
                        return cachedScore
                    case .lowerBound:
                        if cachedScore >= beta { return cachedScore }
                        if cachedScore > alpha { alpha = cachedScore }
                    case .upperBound:
                        if cachedScore <= alpha { return cachedScore }
                    }
                }
            }

            let inCheck = XiangqiRules.isInCheck(board: board, color: board.sideToMove)
            var effectiveDepth = depth
            // 被将军时延伸 1 层（中/高/大师启用），避免水平线效应
            if inCheck && (isHint || difficulty != .easy) && ply < 16 {
                effectiveDepth += 1
            }

            if effectiveDepth <= 0 {
                if maxQuiescenceDepth > 0 {
                    return quiescence(board: &board, alpha: alpha, beta: beta, qDepth: maxQuiescenceDepth, ply: ply)
                } else {
                    return XiangqiEvaluator.evaluate(board: board, profile: evalProfile)
                }
            }

            // 2. 空着裁剪（Null Move Pruning）：非 PV 节点、未被将军、深度 >= 3 且非无大子残局
            if useNullMove && allowNullMove && !isPVNode && !inCheck && effectiveDepth >= 3 &&
                board.hasNonPawnMajorPiece(for: board.sideToMove) {
                let reduction = (effectiveDepth >= 6) ? 3 : 2
                board.makeNullMove()
                let nullScore = -alphaBeta(
                    board: &board,
                    depth: effectiveDepth - 1 - reduction,
                    alpha: -beta,
                    beta: -beta + 1,
                    ply: ply + 1,
                    allowNullMove: false
                )
                board.unmakeNullMove()
                if timeUp { return 0 }
                if nullScore >= beta && nullScore < XiangqiAI.mateScore - 500 {
                    return beta
                }
            }

            let pseudoMoves = XiangqiRules.generatePseudoLegalMoves(for: board.sideToMove, in: board)
            let orderedMoves = orderMoves(pseudoMoves, in: board, ttMoveKey: ttMoveKey, ply: ply)

            let k1 = (ply < XiangqiAI.maxPly) ? killers[ply][0] : -1
            let k2 = (ply < XiangqiAI.maxPly) ? killers[ply][1] : -1

            var bestScore = -XiangqiAI.infinityScore
            var bestMoveKey = -1
            var legalCount = 0
            let mover = board.sideToMove

            for move in orderedMoves {
                board.makeMove(move)
                if XiangqiRules.areGeneralsFacing(in: board) || XiangqiRules.isInCheck(board: board, color: mover) {
                    board.unmakeLastMove()
                    continue
                }
                legalCount += 1

                let score: Int
                if legalCount == 1 || !usePVS {
                    score = -alphaBeta(
                        board: &board,
                        depth: effectiveDepth - 1,
                        alpha: -beta,
                        beta: -alpha,
                        ply: ply + 1,
                        allowNullMove: true
                    )
                } else {
                    let givesCheck = XiangqiRules.isInCheck(board: board, color: board.sideToMove)
                    let canReduce = useLMR && effectiveDepth >= 3 && legalCount >= 4 &&
                        !inCheck && !givesCheck && move.capturedPiece == nil &&
                        move.compactKey != k1 && move.compactKey != k2

                    let reducedDepth: Int
                    if canReduce {
                        let r = (effectiveDepth >= 6 && legalCount >= 10) ? 2 : 1
                        reducedDepth = max(1, effectiveDepth - 1 - r)
                    } else {
                        reducedDepth = effectiveDepth - 1
                    }

                    // 零窗口探测（PVS + LMR）
                    var s = -alphaBeta(
                        board: &board,
                        depth: reducedDepth,
                        alpha: -alpha - 1,
                        beta: -alpha,
                        ply: ply + 1,
                        allowNullMove: true
                    )
                    // 缩减搜出好分时先恢复满深度零窗口复核
                    if canReduce && s > alpha && !timeUp {
                        s = -alphaBeta(
                            board: &board,
                            depth: effectiveDepth - 1,
                            alpha: -alpha - 1,
                            beta: -alpha,
                            ply: ply + 1,
                            allowNullMove: true
                        )
                    }
                    // 确实超过 alpha 且未达 beta 时做全窗口精确重搜
                    if s > alpha && s < beta && !timeUp {
                        s = -alphaBeta(
                            board: &board,
                            depth: effectiveDepth - 1,
                            alpha: -beta,
                            beta: -alpha,
                            ply: ply + 1,
                            allowNullMove: true
                        )
                    }
                    score = s
                }
                board.unmakeLastMove()

                if timeUp { return 0 }

                if score > bestScore {
                    bestScore = score
                    bestMoveKey = move.compactKey
                    if score > alpha {
                        alpha = score
                        if alpha >= beta {
                            // Beta 剪枝：记录杀手着法与历史启发
                            if move.capturedPiece == nil {
                                recordKiller(moveKey: move.compactKey, ply: ply)
                                if let movedPiece = board.piece(at: move.from) {
                                    let hIdx = movedPiece.zobristPieceIndex * BoardPosition.totalSquares + move.to.index
                                    historyTable[hIdx] = min(historyTable[hIdx] + effectiveDepth * effectiveDepth, 30_000)
                                }
                            }
                            break
                        }
                    }
                }
            }

            if legalCount == 0 {
                // 中国象棋中绝杀与困毙均判无合法走子方负
                return -XiangqiAI.mateScore + ply
            }

            // 写入置换表（深度优先替换策略，保留更有价值的深层节点）
            let flag: TTFlag
            if bestScore <= originalAlpha {
                flag = .upperBound
            } else if bestScore >= beta {
                flag = .lowerBound
            } else {
                flag = .exact
            }

            let existing = tt[ttIdx]
            if existing.depth < 0 || existing.key == board.zobristHash || Int16(effectiveDepth) >= existing.depth - 1 {
                tt[ttIdx] = TTEntry(
                    key: board.zobristHash,
                    depth: Int16(effectiveDepth),
                    score: Int32(storeMateScore(bestScore, ply: ply)),
                    flag: flag,
                    bestMoveKey: Int32(bestMoveKey)
                )
            }
            return bestScore
        }

        // MARK: - 静态搜索（延伸吃子与解将/应将着法，彻底消除地平线效应）

        private func quiescence(
            board: inout XiangqiBoard,
            alpha initialAlpha: Int,
            beta: Int,
            qDepth: Int,
            ply: Int
        ) -> Int {
            nodesVisited += 1
            if (nodesVisited & 1023) == 0 && shouldStop() {
                timeUp = true
                return 0
            }

            if ply >= XiangqiAI.maxPly - 1 {
                return XiangqiEvaluator.evaluate(board: board, profile: evalProfile)
            }

            let inCheck = XiangqiRules.isInCheck(board: board, color: board.sideToMove)
            var alpha = initialAlpha

            // 被将军时不可直接静态评估，必须生成全部合法解将着法（同时可捕获底叶绝杀）
            if inCheck && qDepth > -4 {
                let evasions = XiangqiRules.generatePseudoLegalMoves(for: board.sideToMove, in: board)
                let ordered = orderMoves(evasions, in: board, ttMoveKey: -1, ply: ply)
                let mover = board.sideToMove
                var legalCount = 0

                for move in ordered {
                    board.makeMove(move)
                    if XiangqiRules.areGeneralsFacing(in: board) || XiangqiRules.isInCheck(board: board, color: mover) {
                        board.unmakeLastMove()
                        continue
                    }
                    legalCount += 1
                    let score = -quiescence(
                        board: &board,
                        alpha: -beta,
                        beta: -alpha,
                        qDepth: qDepth - 1,
                        ply: ply + 1
                    )
                    board.unmakeLastMove()

                    if timeUp { return 0 }
                    if score >= beta { return beta }
                    if score > alpha { alpha = score }
                }

                if legalCount == 0 {
                    return -XiangqiAI.mateScore + ply
                }
                return alpha
            }

            let standPat = XiangqiEvaluator.evaluate(board: board, profile: evalProfile)
            if standPat >= beta || qDepth <= 0 {
                return standPat
            }

            if standPat > alpha {
                alpha = standPat
            }

            let captures = XiangqiRules.generatePseudoLegalMoves(
                for: board.sideToMove,
                in: board,
                capturesOnly: true
            )
            if captures.isEmpty {
                return standPat
            }

            let orderedCaptures = orderMoves(captures, in: board, ttMoveKey: -1, ply: ply)
            let mover = board.sideToMove

            for move in orderedCaptures {
                // Delta 剪枝：即便吃掉目标棋子也无法追上 alpha 则跳过
                if let cap = move.capturedPiece,
                   standPat + XiangqiEvaluator.baseValue(of: cap.type) + 220 < alpha {
                    continue
                }

                board.makeMove(move)
                if XiangqiRules.areGeneralsFacing(in: board) || XiangqiRules.isInCheck(board: board, color: mover) {
                    board.unmakeLastMove()
                    continue
                }

                let score = -quiescence(
                    board: &board,
                    alpha: -beta,
                    beta: -alpha,
                    qDepth: qDepth - 1,
                    ply: ply + 1
                )
                board.unmakeLastMove()

                if timeUp { return 0 }

                if score >= beta {
                    return beta
                }
                if score > alpha {
                    alpha = score
                }
            }

            return alpha
        }

        // MARK: - 着法排序（置换表最佳着 > MVV-LVA 吃子 > 杀手启发 > 历史启发）

        private func orderMoves(
            _ moves: [ChessMove],
            in board: XiangqiBoard,
            ttMoveKey: Int,
            ply: Int
        ) -> [ChessMove] {
            guard moves.count > 1 else { return moves }
            let k1 = (ply < XiangqiAI.maxPly) ? killers[ply][0] : -1
            let k2 = (ply < XiangqiAI.maxPly) ? killers[ply][1] : -1

            var scored: [(move: ChessMove, weight: Int)] = []
            scored.reserveCapacity(moves.count)

            for move in moves {
                let key = move.compactKey
                let weight: Int
                if key == ttMoveKey {
                    weight = 1_000_000
                } else if let victim = move.capturedPiece {
                    let attacker = board.squares[move.from.index]
                    let victimVal = XiangqiEvaluator.baseValue(of: victim.type)
                    let attackerVal = attacker.map { XiangqiEvaluator.baseValue(of: $0.type) } ?? 100
                    // MVV-LVA：优先用小子吃大子
                    weight = 500_000 + victimVal * 10 - attackerVal
                } else if key == k1 {
                    weight = 400_000
                } else if key == k2 {
                    weight = 350_000
                } else if let attacker = board.squares[move.from.index] {
                    weight = historyTable[attacker.zobristPieceIndex * BoardPosition.totalSquares + move.to.index]
                } else {
                    weight = 0
                }
                scored.append((move, weight))
            }

            scored.sort { $0.weight > $1.weight }
            return scored.map(\.move)
        }

        private func recordKiller(moveKey: Int, ply: Int) {
            guard ply < XiangqiAI.maxPly else { return }
            if killers[ply][0] != moveKey {
                killers[ply][1] = killers[ply][0]
                killers[ply][0] = moveKey
            }
        }

        @inline(__always)
        private func shouldStop() -> Bool {
            if Task.isCancelled {
                return true
            }
            return (CFAbsoluteTimeGetCurrent() - startTime) >= hardTimeBudgetSeconds
        }

        @inline(__always)
        private func storeMateScore(_ score: Int, ply: Int) -> Int {
            if score > XiangqiAI.mateScore - 500 {
                return score + ply
            } else if score < -XiangqiAI.mateScore + 500 {
                return score - ply
            }
            return score
        }

        @inline(__always)
        private func restoreMateScore(_ score: Int, ply: Int) -> Int {
            if score > XiangqiAI.mateScore - 500 {
                return score - ply
            } else if score < -XiangqiAI.mateScore + 500 {
                return score + ply
            }
            return score
        }
    }
}

/// 协议适配：实现 OpponentMoveProvider，方便无缝切换远端 WebSocket 对手
public struct LocalAIOpponentProvider: OpponentMoveProvider {
    private let ai = XiangqiAI()
    public let difficulty: AIDifficulty

    public init(difficulty: AIDifficulty) {
        self.difficulty = difficulty
    }

    public func requestMove(for board: XiangqiBoard) async -> AISearchResult? {
        await ai.findBestMove(for: board, difficulty: difficulty)
    }
}
