import Foundation

/// 中国象棋完整规则引擎（纯 Swift，无 UI 依赖）
public enum XiangqiRules {
    private static let orthogonalDirs: [(Int, Int)] = [(1, 0), (-1, 0), (0, 1), (0, -1)]
    private static let advisorDirs: [(Int, Int)] = [(1, 1), (1, -1), (-1, 1), (-1, -1)]
    private static let elephantSteps: [(df: Int, dr: Int, eyeDf: Int, eyeDr: Int)] = [
        (2, 2, 1, 1),
        (2, -2, 1, -1),
        (-2, 2, -1, 1),
        (-2, -2, -1, -1)
    ]
    /// 马走日与对应别马腿偏移
    private static let horseSteps: [(df: Int, dr: Int, legDf: Int, legDr: Int)] = [
        (2, 1, 1, 0),
        (2, -1, 1, 0),
        (-2, 1, -1, 0),
        (-2, -1, -1, 0),
        (1, 2, 0, 1),
        (-1, 2, 0, 1),
        (1, -2, 0, -1),
        (-1, -2, 0, -1)
    ]
    /// 从将/帅反查敌方马攻击偏移与马腿位置（马腿为将/帅四个斜角）
    private static let reverseHorseChecks: [(df: Int, dr: Int, legDf: Int, legDr: Int)] = [
        (-2, -1, -1, -1),
        (-2, 1, -1, 1),
        (2, -1, 1, -1),
        (2, 1, 1, 1),
        (-1, -2, -1, -1),
        (1, -2, 1, -1),
        (-1, 2, -1, 1),
        (1, 2, 1, 1)
    ]

    // MARK: - 飞将与将军检测

    /// 判断红帅与黑将是否直接照面（同一列且中间无任何棋子）
    public static func areGeneralsFacing(in board: XiangqiBoard) -> Bool {
        let redIdx = board.redGeneralIndex
        let blackIdx = board.blackGeneralIndex
        guard redIdx >= 0, blackIdx >= 0 else { return false }

        let redFile = redIdx % 9
        let blackFile = blackIdx % 9
        guard redFile == blackFile else { return false }

        let topRank = min(redIdx / 9, blackIdx / 9)
        let bottomRank = max(redIdx / 9, blackIdx / 9)
        if bottomRank - topRank <= 1 {
            return true
        }
        for r in (topRank + 1)..<bottomRank {
            if board.squares[r * 9 + redFile] != nil {
                return false
            }
        }
        return true
    }

    /// 判断指定阵营的将/帅是否正在被敌方攻击（将军）
    public static func isInCheck(board: XiangqiBoard, color: PieceColor) -> Bool {
        let generalIdx = board.generalIndex(for: color)
        guard generalIdx >= 0 else { return true }

        let gf = generalIdx % 9
        let gr = generalIdx / 9
        let enemy = color.opposite

        // 1. 车、炮、飞将（四个正交方向射线检测）
        for (df, dr) in orthogonalDirs {
            var f = gf + df
            var r = gr + dr
            var jumpedScreen = false
            while f >= 0 && f < 9 && r >= 0 && r < 10 {
                if let p = board.squares[r * 9 + f] {
                    if !jumpedScreen {
                        if p.color == enemy && (p.type == .chariot || p.type == .general) {
                            return true
                        }
                        jumpedScreen = true
                    } else {
                        if p.color == enemy && p.type == .cannon {
                            return true
                        }
                        break
                    }
                }
                f += df
                r += dr
            }
        }

        // 2. 敌方马攻击（严格校验别马腿）
        for check in reverseHorseChecks {
            let hf = gf + check.df
            let hr = gr + check.dr
            guard hf >= 0 && hf < 9 && hr >= 0 && hr < 10 else { continue }
            if let p = board.squares[hr * 9 + hf], p.color == enemy && p.type == .horse {
                let legF = gf + check.legDf
                let legR = gr + check.legDr
                if board.squares[legR * 9 + legF] == nil {
                    return true
                }
            }
        }

        // 3. 敌方过河兵/卒攻击（不可后退，仅前方与左右相邻）
        let enemyPawnForwardFromGeneral = (color == .red) ? -1 : 1
        let pawnAttackCoords: [(Int, Int)] = [
            (gf, gr + enemyPawnForwardFromGeneral),
            (gf - 1, gr),
            (gf + 1, gr)
        ]
        for (pf, pr) in pawnAttackCoords {
            guard pf >= 0 && pf < 9 && pr >= 0 && pr < 10 else { continue }
            if let p = board.squares[pr * 9 + pf], p.color == enemy && p.type == .pawn {
                return true
            }
        }

        return false
    }

    // MARK: - 走法生成

    /// 生成指定阵营的全部伪合法走法（可选择仅生成吃子走法用于静态搜索）
    public static func generatePseudoLegalMoves(
        for color: PieceColor,
        in board: XiangqiBoard,
        capturesOnly: Bool = false
    ) -> [ChessMove] {
        var moves: [ChessMove] = []
        moves.reserveCapacity(capturesOnly ? 16 : 44)

        for idx in 0..<BoardPosition.totalSquares {
            guard let piece = board.squares[idx], piece.color == color else { continue }
            let from = BoardPosition(index: idx)
            appendPseudoLegalMoves(
                for: piece,
                from: from,
                in: board,
                capturesOnly: capturesOnly,
                into: &moves
            )
        }
        return moves
    }

    /// 生成指定阵营的全部严格合法走法（已过滤导致己方被将军或飞将照面的走法）
    public static func generateLegalMoves(
        for color: PieceColor,
        in board: XiangqiBoard,
        capturesOnly: Bool = false
    ) -> [ChessMove] {
        let pseudo = generatePseudoLegalMoves(for: color, in: board, capturesOnly: capturesOnly)
        var mutableBoard = board
        var legal: [ChessMove] = []
        legal.reserveCapacity(pseudo.count)

        for move in pseudo {
            mutableBoard.makeMove(move)
            let safe = !areGeneralsFacing(in: mutableBoard) && !isInCheck(board: mutableBoard, color: color)
            mutableBoard.unmakeLastMove()
            if safe {
                legal.append(move)
            }
        }
        return legal
    }

    /// 生成单个棋子的全部严格合法落点走法（用于棋盘 UI 高亮）
    public static func legalMoves(from pos: BoardPosition, in board: XiangqiBoard) -> [ChessMove] {
        guard pos.isValid,
              let piece = board.piece(at: pos),
              piece.color == board.sideToMove else {
            return []
        }

        var pseudo: [ChessMove] = []
        appendPseudoLegalMoves(for: piece, from: pos, in: board, capturesOnly: false, into: &pseudo)

        var mutableBoard = board
        var legal: [ChessMove] = []
        legal.reserveCapacity(pseudo.count)

        for move in pseudo {
            mutableBoard.makeMove(move)
            let safe = !areGeneralsFacing(in: mutableBoard) && !isInCheck(board: mutableBoard, color: piece.color)
            mutableBoard.unmakeLastMove()
            if safe {
                legal.append(move)
            }
        }
        return legal
    }

    /// 校验从 from 到 to 是否为当前轮次的合法走法
    public static func validateMove(from: BoardPosition, to: BoardPosition, in board: XiangqiBoard) -> ChessMove? {
        legalMoves(from: from, in: board).first { $0.to == to }
    }

    /// 检测长将违规方（同一方在重复局面循环中连续将军达到 minOccurrences 次时，禁止判和，判将军方长将违规负）
    public static func perpetualCheckLoser(in board: XiangqiBoard, minOccurrences: Int = 3) -> PieceColor? {
        let hashes = board.positionHashHistory
        let checks = board.checkHistory
        let n = hashes.count
        guard n >= 5, checks.count == n else { return nil }

        let currentHash = board.zobristHash
        var matchIndices: [Int] = []
        for i in 0..<n where hashes[i] == currentHash {
            matchIndices.append(i)
        }
        guard matchIndices.count >= minOccurrences else { return nil }

        let lastIdx = n - 1
        let startIdx = matchIndices[matchIndices.count - minOccurrences]
        guard startIdx < lastIdx else { return nil }

        let lastMover = board.sideToMove.opposite
        let currentSide = board.sideToMove

        var lastMoverMoves = 0
        var lastMoverAllChecks = true
        var currentSideMoves = 0
        var currentSideAllChecks = true

        for k in (startIdx + 1)...lastIdx {
            if (lastIdx - k) % 2 == 0 {
                lastMoverMoves += 1
                if !checks[k] { lastMoverAllChecks = false }
            } else {
                currentSideMoves += 1
                if !checks[k] { currentSideAllChecks = false }
            }
        }

        let lastMoverPerpetual = lastMoverMoves > 0 && lastMoverAllChecks
        let currentSidePerpetual = currentSideMoves > 0 && currentSideAllChecks

        if lastMoverPerpetual && !currentSidePerpetual {
            return lastMover
        }
        if currentSidePerpetual && !lastMoverPerpetual {
            return currentSide
        }
        return nil
    }

    /// 评估当前局面的终局/将军状态
    public static func evaluateStatus(for board: XiangqiBoard) -> GameStatus {
        let currentSide = board.sideToMove
        let legalMoves = generateLegalMoves(for: currentSide, in: board)

        if legalMoves.isEmpty {
            let winner = currentSide.opposite
            if isInCheck(board: board, color: currentSide) {
                return .finished(winner: winner, reason: .checkmate)
            } else {
                // 中国象棋中“困毙”（无子可动）判负
                return .finished(winner: winner, reason: .stalemate)
            }
        }

        // 三次重复局面：先严格区分「长将违规判负」与纯「重复局面和棋」
        if board.currentPositionRepetitionCount() >= 3 {
            if let violator = perpetualCheckLoser(in: board, minOccurrences: 3) {
                return .finished(winner: violator.opposite, reason: .perpetualCheckLoss)
            }
            return .finished(winner: nil, reason: .repetitionDraw)
        }

        // 自然限着（60 回合即 120 步无吃子自动判和）
        if board.halfMoveClock >= 120 {
            return .finished(winner: nil, reason: .sixtyMoveDraw)
        }

        // 死局自动判和：双方均无车、马、炮及过河兵/卒等有效进攻子力
        if board.attackingPieceCount == 0 {
            return .finished(winner: nil, reason: .insufficientMaterialDraw)
        }

        if isInCheck(board: board, color: currentSide) {
            return .check(currentSide)
        }
        return .playing
    }

    // MARK: - 各兵种走法细节

    private static func appendPseudoLegalMoves(
        for piece: Piece,
        from: BoardPosition,
        in board: XiangqiBoard,
        capturesOnly: Bool,
        into moves: inout [ChessMove]
    ) {
        let color = piece.color
        let f = from.file
        let r = from.rank

        @inline(__always)
        func tryAddTarget(file tf: Int, rank tr: Int) {
            guard tf >= 0 && tf < 9 && tr >= 0 && tr < 10 else { return }
            let targetPiece = board.squares[tr * 9 + tf]
            if let tp = targetPiece {
                if tp.color != color {
                    moves.append(ChessMove(from: from, to: BoardPosition(file: tf, rank: tr), capturedPiece: tp))
                }
            } else if !capturesOnly {
                moves.append(ChessMove(from: from, to: BoardPosition(file: tf, rank: tr), capturedPiece: nil))
            }
        }

        switch piece.type {
        case .general:
            // 九宫格内直走一格
            for (df, dr) in orthogonalDirs {
                let tf = f + df
                let tr = r + dr
                let target = BoardPosition(file: tf, rank: tr)
                if target.isInPalace(for: color) {
                    tryAddTarget(file: tf, rank: tr)
                }
            }

        case .advisor:
            // 九宫格内斜走一格
            for (df, dr) in advisorDirs {
                let tf = f + df
                let tr = r + dr
                let target = BoardPosition(file: tf, rank: tr)
                if target.isInPalace(for: color) {
                    tryAddTarget(file: tf, rank: tr)
                }
            }

        case .elephant:
            // 田字走法，塞象眼阻挡，且不可过河
            for step in elephantSteps {
                let tf = f + step.df
                let tr = r + step.dr
                let target = BoardPosition(file: tf, rank: tr)
                guard target.isValid && target.isOnHomeSide(for: color) else { continue }
                let eyeF = f + step.eyeDf
                let eyeR = r + step.eyeDr
                if board.squares[eyeR * 9 + eyeF] == nil {
                    tryAddTarget(file: tf, rank: tr)
                }
            }

        case .horse:
            // 日字走法，严格校验别马腿
            for step in horseSteps {
                let tf = f + step.df
                let tr = r + step.dr
                guard tf >= 0 && tf < 9 && tr >= 0 && tr < 10 else { continue }
                let legF = f + step.legDf
                let legR = r + step.legDr
                if board.squares[legR * 9 + legF] == nil {
                    tryAddTarget(file: tf, rank: tr)
                }
            }

        case .chariot:
            // 横竖直走，遇子停步（敌子可吃）
            for (df, dr) in orthogonalDirs {
                var tf = f + df
                var tr = r + dr
                while tf >= 0 && tf < 9 && tr >= 0 && tr < 10 {
                    if let targetPiece = board.squares[tr * 9 + tf] {
                        if targetPiece.color != color {
                            moves.append(ChessMove(from: from, to: BoardPosition(file: tf, rank: tr), capturedPiece: targetPiece))
                        }
                        break
                    } else if !capturesOnly {
                        moves.append(ChessMove(from: from, to: BoardPosition(file: tf, rank: tr), capturedPiece: nil))
                    }
                    tf += df
                    tr += dr
                }
            }

        case .cannon:
            // 不吃子同车，吃子必须隔恰好一子（炮架）
            for (df, dr) in orthogonalDirs {
                var tf = f + df
                var tr = r + dr
                var hasScreen = false
                while tf >= 0 && tf < 9 && tr >= 0 && tr < 10 {
                    if let targetPiece = board.squares[tr * 9 + tf] {
                        if !hasScreen {
                            hasScreen = true
                        } else {
                            if targetPiece.color != color {
                                moves.append(ChessMove(from: from, to: BoardPosition(file: tf, rank: tr), capturedPiece: targetPiece))
                            }
                            break
                        }
                    } else if !hasScreen && !capturesOnly {
                        moves.append(ChessMove(from: from, to: BoardPosition(file: tf, rank: tr), capturedPiece: nil))
                    }
                    tf += df
                    tr += dr
                }
            }

        case .pawn:
            // 过河前仅向前一格；过河后可向前或左右横走一格，不可后退
            let forwardDr = (color == .red) ? -1 : 1
            tryAddTarget(file: f, rank: r + forwardDr)
            if from.hasCrossedRiver(for: color) {
                tryAddTarget(file: f - 1, rank: r)
                tryAddTarget(file: f + 1, rank: r)
            }
        }
    }
}
