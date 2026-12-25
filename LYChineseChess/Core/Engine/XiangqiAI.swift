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

/// 纯 Swift 三档中国象棋 AI 引擎（Alpha-Beta + MVV-LVA + 杀手启发 + 历史启发 + 置换表 + 迭代加深 + 静态搜索）
public final class XiangqiAI: Sendable {
    private static let infinityScore = 100_000
    private static let mateScore = 50_000
    private static let ttSize = 65_536
    private static let ttMask = ttSize - 1
    private static let maxPly = 64

    public init() {}

    /// 异步计算指定难度下 AI 的最佳走法（运行在后台线程，绝不阻塞主线程 UI）
    public func findBestMove(
        for board: XiangqiBoard,
        difficulty: AIDifficulty
    ) async -> AISearchResult? {
        await Task.detached(priority: .userInitiated) {
            let worker = SearchWorker(difficulty: difficulty, isHint: false)
            return worker.search(initialBoard: board)
        }.value
    }

    /// 异步计算玩家“提示”推荐走法（复用高级评估与快速搜索，无随机失误）
    public func computeHint(for board: XiangqiBoard) async -> AISearchResult? {
        await Task.detached(priority: .userInitiated) {
            let worker = SearchWorker(difficulty: .medium, isHint: true)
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
        private let timeBudgetSeconds: Double
        private let openingBookMaxPly: Int

        private var tt: [TTEntry]
        private var killers: [[Int]]
        private var historyTable: [Int] // 14 * 90
        private var startTime: CFAbsoluteTime = 0
        private var nodesVisited: Int = 0
        private var timeUp: Bool = false

        init(difficulty: AIDifficulty, isHint: Bool) {
            self.difficulty = difficulty
            self.isHint = isHint

            if isHint {
                self.evalProfile = .fullTactical
                self.maxDepth = 4
                self.maxQuiescenceDepth = 4
                self.timeBudgetSeconds = 0.55
                self.openingBookMaxPly = 6
            } else {
                switch difficulty {
                case .easy:
                    self.evalProfile = .materialOnly
                    self.maxDepth = 2
                    self.maxQuiescenceDepth = 0
                    self.timeBudgetSeconds = 0.20
                    self.openingBookMaxPly = 0
                case .medium:
                    self.evalProfile = .materialAndPST
                    self.maxDepth = 4
                    self.maxQuiescenceDepth = 3
                    self.timeBudgetSeconds = 0.55
                    self.openingBookMaxPly = 4
                case .hard:
                    self.evalProfile = .fullTactical
                    self.maxDepth = 6
                    self.maxQuiescenceDepth = 8
                    self.timeBudgetSeconds = 1.85
                    self.openingBookMaxPly = 8
                }
            }

            self.tt = Array(repeating: TTEntry(), count: XiangqiAI.ttSize)
            self.killers = Array(repeating: [-1, -1], count: XiangqiAI.maxPly)
            self.historyTable = Array(repeating: 0, count: 14 * BoardPosition.totalSquares)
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

            // 1. 开局库查询（初级关闭，中级 3~4 步，高级 6~8 步）
            if openingBookMaxPly > 0,
               let bookMove = OpeningBook.shared.lookup(
                   for: initialBoard,
                   maxPly: openingBookMaxPly,
                   preferTop: (difficulty == .hard || isHint)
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

            // 高级模式残局子力减少后自动加深搜索深度
            var targetDepth = maxDepth
            if !isHint && difficulty == .hard {
                let pieceCount = initialBoard.totalPieceCount
                if pieceCount <= 12 {
                    targetDepth = 7
                } else if pieceCount <= 18 {
                    targetDepth = 6
                }
            }

            var board = initialBoard
            var completedDepth = 0
            var rankedMoves: [(move: ChessMove, score: Int)] = rootLegalMoves.map { ($0, 0) }
            var bestScoreSoFar = -XiangqiAI.infinityScore

            // 2. 迭代加深搜索
            for depth in 1...targetDepth {
                if depth > 1 && shouldStop() {
                    break
                }

                // 优先搜索上一层排序靠前的着法
                let orderedMoves: [ChessMove]
                if depth == 1 {
                    orderedMoves = orderMoves(rootLegalMoves, in: board, ttMoveKey: -1, ply: 0)
                } else {
                    orderedMoves = rankedMoves.map(\.move)
                }

                var currentScores: [(move: ChessMove, score: Int)] = []
                currentScores.reserveCapacity(orderedMoves.count)

                var alpha = -XiangqiAI.infinityScore
                let beta = XiangqiAI.infinityScore
                var depthAborted = false

                for (index, move) in orderedMoves.enumerated() {
                    board.makeMove(move)
                    let score: Int
                    if index == 0 || (!isHint && difficulty != .hard) {
                        // 初级/中级需要多个候选着法的准确分值以支持候选池采样，使用全窗口
                        score = -alphaBeta(
                            board: &board,
                            depth: depth - 1,
                            alpha: -beta,
                            beta: -alpha,
                            ply: 1
                        )
                    } else {
                        // 高级/提示使用主要变例搜索（PVS）显著加速剪枝
                        var s = -alphaBeta(
                            board: &board,
                            depth: depth - 1,
                            alpha: -alpha - 1,
                            beta: -alpha,
                            ply: 1
                        )
                        if s > alpha && s < beta && !timeUp {
                            s = -alphaBeta(
                                board: &board,
                                depth: depth - 1,
                                alpha: -beta,
                                beta: -alpha,
                                ply: 1
                            )
                        }
                        score = s
                    }
                    board.unmakeLastMove()

                    if timeUp && depth > 1 {
                        depthAborted = true
                        break
                    }

                    currentScores.append((move, score))
                    if score > alpha && (isHint || difficulty == .hard) {
                        alpha = score
                    }
                }

                if !depthAborted && !currentScores.isEmpty {
                    currentScores.sort { $0.score > $1.score }
                    rankedMoves = currentScores
                    bestScoreSoFar = currentScores[0].score
                    completedDepth = depth

                    // 已找到必杀着法，提前结束搜索
                    if abs(bestScoreSoFar) >= XiangqiAI.mateScore - 100 {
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

        private func selectMoveFromCandidates(
            _ ranked: [(move: ChessMove, score: Int)]
        ) -> (move: ChessMove, score: Int) {
            guard !ranked.isEmpty else {
                fatalError("selectMoveFromCandidates called with empty candidates")
            }
            if isHint || difficulty == .hard || ranked.count == 1 {
                // 高级与提示：0 随机失误，严格选取最高分
                return ranked[0]
            }

            // 过滤掉会直接触发长将违规判负或立即被杀的候选着法（若存在其它安全走法）
            let safeRanked = ranked.filter { $0.score > -XiangqiAI.mateScore + 500 }
            let effectiveRanked = safeRanked.isEmpty ? ranked : safeRanked

            switch difficulty {
            case .easy:
                // 初级：从前 4~5 个候选走法中按权重随机挑选（约 20% 概率漏防/失误）
                let topCount = min(5, effectiveRanked.count)
                let pool = Array(effectiveRanked.prefix(topCount))
                let blunderRoll = Double.random(in: 0..<1)
                if blunderRoll < 0.20 && pool.count >= 3 {
                    // 约 20% 概率落到第 3~5 候选着法，模拟入门新手偶发漏防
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
                // 中级：从前 2 个候选走法中挑选（若第 2 步差距过大导致直接送杀则保留第 1 步）
                if effectiveRanked.count >= 2 && (effectiveRanked[0].score - effectiveRanked[1].score) <= 120 {
                    return Bool.random() ? effectiveRanked[0] : effectiveRanked[1]
                }
                return effectiveRanked[0]

            case .hard:
                return effectiveRanked[0]
            }
        }

        // MARK: - Alpha-Beta 主搜索

        private func alphaBeta(
            board: inout XiangqiBoard,
            depth: Int,
            alpha initialAlpha: Int,
            beta: Int,
            ply: Int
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

            // 置换表查询
            let ttIdx = Int(board.zobristHash & UInt64(XiangqiAI.ttMask))
            let ttEntry = tt[ttIdx]
            var ttMoveKey = -1
            if ttEntry.key == board.zobristHash && ttEntry.depth >= 0 {
                ttMoveKey = Int(ttEntry.bestMoveKey)
                if Int(ttEntry.depth) >= depth {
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
            // 被将军时延伸 1 层（仅中高级启用），避免水平线效应
            if inCheck && (isHint || difficulty != .easy) && ply < 12 {
                effectiveDepth += 1
            }

            if effectiveDepth <= 0 {
                if maxQuiescenceDepth > 0 {
                    return quiescence(board: &board, alpha: alpha, beta: beta, qDepth: maxQuiescenceDepth, ply: ply)
                } else {
                    return XiangqiEvaluator.evaluate(board: board, profile: evalProfile)
                }
            }

            let pseudoMoves = XiangqiRules.generatePseudoLegalMoves(for: board.sideToMove, in: board)
            let orderedMoves = orderMoves(pseudoMoves, in: board, ttMoveKey: ttMoveKey, ply: ply)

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

                let score = -alphaBeta(
                    board: &board,
                    depth: effectiveDepth - 1,
                    alpha: -beta,
                    beta: -alpha,
                    ply: ply + 1
                )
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

            // 写入置换表
            let flag: TTFlag
            if bestScore <= originalAlpha {
                flag = .upperBound
            } else if bestScore >= beta {
                flag = .lowerBound
            } else {
                flag = .exact
            }

            tt[ttIdx] = TTEntry(
                key: board.zobristHash,
                depth: Int16(effectiveDepth),
                score: Int32(storeMateScore(bestScore, ply: ply)),
                flag: flag,
                bestMoveKey: Int32(bestMoveKey)
            )
            return bestScore
        }

        // MARK: - 静态搜索（仅搜索吃子着法，消除战术水平线效应）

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

            let standPat = XiangqiEvaluator.evaluate(board: board, profile: evalProfile)
            if standPat >= beta || qDepth <= 0 || ply >= XiangqiAI.maxPly - 1 {
                return standPat
            }

            var alpha = max(initialAlpha, standPat)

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
                   standPat + XiangqiEvaluator.baseValue(of: cap.type) + 180 < alpha {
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

        // MARK: - 着法排序（置换表最佳着 -> MVV-LVA 吃子 -> 杀手启发 -> 历史启发）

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
            return (CFAbsoluteTimeGetCurrent() - startTime) >= timeBudgetSeconds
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

/// 协议适配：实现 OpponentMoveProvider，方便第二阶段无缝切换远端 WebSocket 对手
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
