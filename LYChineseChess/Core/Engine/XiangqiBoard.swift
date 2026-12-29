import Foundation

/// 悔棋与搜索回溯所需的轻量状态快照
public struct MoveUndoRecord: Equatable, Sendable {
    public let move: ChessMove
    public let movedPiece: Piece
    public let capturedPiece: Piece?
    public let previousHalfMoveClock: Int
    public let previousZobristHash: UInt64
    public let previousRedGeneralIndex: Int
    public let previousBlackGeneralIndex: Int
}

/// 9×10 标准中国象棋棋盘状态（值类型，支持高效 make/unmake 与 FEN 序列化）
public struct XiangqiBoard: Equatable, Sendable {
    public static let initialFEN = "rnbakabnr/9/1c5c1/p1p1p1p1p/9/9/P1P1P1P1P/1C5C1/9/RNBAKABNR w - - 0 1"

    /// 长度为 90 的一维数组，索引 = rank * 9 + file
    public var squares: [Piece?]
    public var sideToMove: PieceColor
    public var halfMoveClock: Int
    public var fullMoveNumber: Int
    public var zobristHash: UInt64
    public var redGeneralIndex: Int
    public var blackGeneralIndex: Int
    public var history: [MoveUndoRecord]
    public var positionHashHistory: [UInt64]
    /// 与 positionHashHistory 等长：记录每一步落子后当前行棋方是否处于被将军状态（用于精准判定长将违规）
    public var checkHistory: [Bool]

    public init() {
        self.squares = Array(repeating: nil, count: BoardPosition.totalSquares)
        self.sideToMove = .red
        self.halfMoveClock = 0
        self.fullMoveNumber = 1
        self.zobristHash = 0
        self.redGeneralIndex = -1
        self.blackGeneralIndex = -1
        self.history = []
        self.positionHashHistory = []
        self.checkHistory = []
        loadStandardInitialPosition()
    }

    public init?(fen: String) {
        self.squares = Array(repeating: nil, count: BoardPosition.totalSquares)
        self.sideToMove = .red
        self.halfMoveClock = 0
        self.fullMoveNumber = 1
        self.zobristHash = 0
        self.redGeneralIndex = -1
        self.blackGeneralIndex = -1
        self.history = []
        self.positionHashHistory = []
        self.checkHistory = []
        guard load(fen: fen) else { return nil }
    }

    public mutating func loadStandardInitialPosition() {
        _ = load(fen: Self.initialFEN)
    }

    /// 从标准象棋 FEN 字符串加载局面
    @discardableResult
    public mutating func load(fen: String) -> Bool {
        let parts = fen.split(separator: " ")
        guard !parts.isEmpty else { return false }

        let ranks = parts[0].split(separator: "/")
        guard ranks.count == BoardPosition.rankCount else { return false }

        var newSquares: [Piece?] = Array(repeating: nil, count: BoardPosition.totalSquares)
        var newRedGeneral = -1
        var newBlackGeneral = -1

        for (rankIdx, rankStr) in ranks.enumerated() {
            var fileIdx = 0
            for ch in rankStr {
                if let emptyCount = ch.wholeNumberValue {
                    fileIdx += emptyCount
                } else if let piece = PieceType.from(fenChar: ch) {
                    guard fileIdx < BoardPosition.fileCount else { return false }
                    let sq = rankIdx * BoardPosition.fileCount + fileIdx
                    newSquares[sq] = piece
                    if piece.type == .general {
                        if piece.color == .red {
                            newRedGeneral = sq
                        } else {
                            newBlackGeneral = sq
                        }
                    }
                    fileIdx += 1
                } else {
                    return false
                }
            }
            guard fileIdx == BoardPosition.fileCount else { return false }
        }

        self.squares = newSquares
        self.redGeneralIndex = newRedGeneral
        self.blackGeneralIndex = newBlackGeneral

        if parts.count >= 2 {
            let sideToken = parts[1].lowercased()
            self.sideToMove = (sideToken == "b") ? .black : .red
        } else {
            self.sideToMove = .red
        }

        if parts.count >= 5, let half = Int(parts[4]) {
            self.halfMoveClock = half
        } else {
            self.halfMoveClock = 0
        }

        if parts.count >= 6, let full = Int(parts[5]) {
            self.fullMoveNumber = max(1, full)
        } else {
            self.fullMoveNumber = 1
        }

        self.history = []
        self.zobristHash = computeFullHash()
        self.positionHashHistory = [self.zobristHash]
        self.checkHistory = [XiangqiRules.isInCheck(board: self, color: self.sideToMove)]
        return true
    }

    /// 导出标准象棋 FEN 字符串（方便联机协议同步与开局库匹配）
    public func toFEN(includeCounters: Bool = true) -> String {
        var rows: [String] = []
        rows.reserveCapacity(BoardPosition.rankCount)
        for rank in 0..<BoardPosition.rankCount {
            var row = ""
            var emptyRun = 0
            for file in 0..<BoardPosition.fileCount {
                if let piece = squares[rank * BoardPosition.fileCount + file] {
                    if emptyRun > 0 {
                        row.append(String(emptyRun))
                        emptyRun = 0
                    }
                    row.append(piece.fenChar)
                } else {
                    emptyRun += 1
                }
            }
            if emptyRun > 0 {
                row.append(String(emptyRun))
            }
            rows.append(row)
        }
        let boardPart = rows.joined(separator: "/")
        let sidePart = sideToMove == .red ? "w" : "b"
        if includeCounters {
            return "\(boardPart) \(sidePart) - - \(halfMoveClock) \(fullMoveNumber)"
        } else {
            return "\(boardPart) \(sidePart)"
        }
    }

    /// 不含回合数的局面键（用于开局库查询）
    public var positionKey: String {
        toFEN(includeCounters: false)
    }

    @inlinable
    public func piece(at pos: BoardPosition) -> Piece? {
        guard pos.isValid else { return nil }
        return squares[pos.index]
    }

    @inlinable
    public func piece(file: Int, rank: Int) -> Piece? {
        guard file >= 0, file < BoardPosition.fileCount,
              rank >= 0, rank < BoardPosition.rankCount else { return nil }
        return squares[rank * BoardPosition.fileCount + file]
    }

    @inlinable
    public func generalIndex(for color: PieceColor) -> Int {
        color == .red ? redGeneralIndex : blackGeneralIndex
    }

    public func computeFullHash() -> UInt64 {
        let zobrist = ZobristHash.shared
        var h: UInt64 = 0
        for idx in 0..<BoardPosition.totalSquares {
            if let piece = squares[idx] {
                h ^= zobrist.key(for: piece, at: idx)
            }
        }
        if sideToMove == .black {
            h ^= zobrist.blackToMoveKey
        }
        return h
    }

    /// 执行一步走子（不做规则合法性校验，供规则层与搜索层复用）
    public mutating func makeMove(_ move: ChessMove) {
        let fromIdx = move.from.index
        let toIdx = move.to.index
        guard let movingPiece = squares[fromIdx] else { return }

        let captured = squares[toIdx]
        let record = MoveUndoRecord(
            move: ChessMove(from: move.from, to: move.to, capturedPiece: captured),
            movedPiece: movingPiece,
            capturedPiece: captured,
            previousHalfMoveClock: halfMoveClock,
            previousZobristHash: zobristHash,
            previousRedGeneralIndex: redGeneralIndex,
            previousBlackGeneralIndex: blackGeneralIndex
        )
        history.append(record)

        let zobrist = ZobristHash.shared
        zobristHash ^= zobrist.key(for: movingPiece, at: fromIdx)
        if let cap = captured {
            zobristHash ^= zobrist.key(for: cap, at: toIdx)
        }
        zobristHash ^= zobrist.key(for: movingPiece, at: toIdx)
        zobristHash ^= zobrist.blackToMoveKey

        squares[fromIdx] = nil
        squares[toIdx] = movingPiece

        if movingPiece.type == .general {
            if movingPiece.color == .red {
                redGeneralIndex = toIdx
            } else {
                blackGeneralIndex = toIdx
            }
        }
        if let cap = captured, cap.type == .general {
            if cap.color == .red {
                redGeneralIndex = -1
            } else {
                blackGeneralIndex = -1
            }
        }

        if captured != nil {
            halfMoveClock = 0
        } else {
            halfMoveClock += 1
        }

        if sideToMove == .black {
            fullMoveNumber += 1
        }
        sideToMove = sideToMove.opposite
        positionHashHistory.append(zobristHash)
        checkHistory.append(XiangqiRules.isInCheck(board: self, color: sideToMove))
    }

    /// 撤销最近一步走子
    @discardableResult
    public mutating func unmakeLastMove() -> MoveUndoRecord? {
        guard let record = history.popLast() else { return nil }
        _ = positionHashHistory.popLast()
        _ = checkHistory.popLast()

        let fromIdx = record.move.from.index
        let toIdx = record.move.to.index

        squares[fromIdx] = record.movedPiece
        squares[toIdx] = record.capturedPiece

        halfMoveClock = record.previousHalfMoveClock
        zobristHash = record.previousZobristHash
        redGeneralIndex = record.previousRedGeneralIndex
        blackGeneralIndex = record.previousBlackGeneralIndex

        sideToMove = sideToMove.opposite
        if sideToMove == .black {
            fullMoveNumber = max(1, fullMoveNumber - 1)
        }
        return record
    }

    /// 当前局面在历史中出现的次数（用于三次重复判和 / 长将检测）
    public func currentPositionRepetitionCount() -> Int {
        var count = 0
        for h in positionHashHistory where h == zobristHash {
            count += 1
        }
        return count
    }

    /// 统计当前残局阶段棋盘剩余总子力数
    public var totalPieceCount: Int {
        var count = 0
        for sq in squares where sq != nil {
            count += 1
        }
        return count
    }

    /// 统计棋盘有效进攻子力总数（车、马、炮及已过河的兵/卒；未过河兵/卒与将帅士象不计入）
    public var attackingPieceCount: Int {
        var count = 0
        for idx in 0..<BoardPosition.totalSquares {
            guard let piece = squares[idx] else { continue }
            switch piece.type {
            case .chariot, .horse, .cannon:
                count += 1
            case .pawn:
                if BoardPosition(index: idx).hasCrossedRiver(for: piece.color) {
                    count += 1
                }
            case .general, .advisor, .elephant:
                break
            }
        }
        return count
    }

    /// 执行空着（供 Null Move Pruning 搜索使用，不移动棋子仅切换行棋方与 Zobrist 哈希）
    public mutating func makeNullMove() {
        zobristHash ^= ZobristHash.shared.blackToMoveKey
        sideToMove = sideToMove.opposite
        positionHashHistory.append(zobristHash)
        checkHistory.append(false)
    }

    /// 撤销空着
    public mutating func unmakeNullMove() {
        _ = positionHashHistory.popLast()
        _ = checkHistory.popLast()
        zobristHash ^= ZobristHash.shared.blackToMoveKey
        sideToMove = sideToMove.opposite
    }

    /// 判断指定阵营是否仍保有车、马、炮等大子（残局缺少大子时禁用空着裁剪以防 zugzwang 误判）
    public func hasNonPawnMajorPiece(for color: PieceColor) -> Bool {
        for case let piece? in squares where piece.color == color {
            if piece.type == .chariot || piece.type == .horse || piece.type == .cannon {
                return true
            }
        }
        return false
    }

    public var lastMove: ChessMove? {
        history.last?.move
    }

    public var plyCount: Int {
        history.count
    }
}
