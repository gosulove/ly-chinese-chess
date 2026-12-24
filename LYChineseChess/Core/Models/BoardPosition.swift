import Foundation

/// 棋盘交点坐标：file(x) 为 0...8（从左到右），rank(y) 为 0...9（黑方底线为 0，红方底线为 9）
public struct BoardPosition: Equatable, Hashable, Codable, Sendable {
    public let file: Int
    public let rank: Int

    public static let fileCount = 9
    public static let rankCount = 10
    public static let totalSquares = 90

    public init(file: Int, rank: Int) {
        self.file = file
        self.rank = rank
    }

    public init(index: Int) {
        self.file = index % BoardPosition.fileCount
        self.rank = index / BoardPosition.fileCount
    }

    @inlinable
    public var index: Int {
        rank * BoardPosition.fileCount + file
    }

    @inlinable
    public var isValid: Bool {
        file >= 0 && file < BoardPosition.fileCount &&
        rank >= 0 && rank < BoardPosition.rankCount
    }

    /// 是否在指定阵营的九宫格内
    @inlinable
    public func isInPalace(for color: PieceColor) -> Bool {
        guard file >= 3 && file <= 5 else { return false }
        return color == .red ? (rank >= 7 && rank <= 9) : (rank >= 0 && rank <= 2)
    }

    /// 是否在指定阵营的己方半场（未过河）
    @inlinable
    public func isOnHomeSide(for color: PieceColor) -> Bool {
        color == .red ? (rank >= 5) : (rank <= 4)
    }

    /// 是否已过河进入敌方半场
    @inlinable
    public func hasCrossedRiver(for color: PieceColor) -> Bool {
        !isOnHomeSide(for: color)
    }

    /// UCCI 坐标编码（例如 "h2" -> file 7, rank 7）
    public var ucciString: String {
        let fileChar = Character(UnicodeScalar(97 + file)!)
        let ucciRank = 9 - rank
        return "\(fileChar)\(ucciRank)"
    }

    public static func from(ucci: String) -> BoardPosition? {
        guard ucci.count == 2 else { return nil }
        let chars = Array(ucci.lowercased())
        guard let ascii = chars[0].asciiValue,
              let rankDigit = chars[1].wholeNumberValue else {
            return nil
        }
        let file = Int(ascii) - 97
        let rank = 9 - rankDigit
        let pos = BoardPosition(file: file, rank: rank)
        return pos.isValid ? pos : nil
    }
}

/// 一步合法走子
public struct ChessMove: Equatable, Hashable, Codable, Sendable {
    public let from: BoardPosition
    public let to: BoardPosition
    public let capturedPiece: Piece?

    public init(from: BoardPosition, to: BoardPosition, capturedPiece: Piece? = nil) {
        self.from = from
        self.to = to
        self.capturedPiece = capturedPiece
    }

    /// 紧凑整数键值（便于置换表与杀手启发快速比较）
    @inlinable
    public var compactKey: Int {
        (from.index << 7) | to.index
    }

    /// UCCI 4字符走法编码（例如 "h2e2"）
    public var ucciNotation: String {
        from.ucciString + to.ucciString
    }

    public static func from(ucci: String) -> ChessMove? {
        guard ucci.count == 4 else { return nil }
        let idx = ucci.index(ucci.startIndex, offsetBy: 2)
        guard let from = BoardPosition.from(ucci: String(ucci[..<idx])),
              let to = BoardPosition.from(ucci: String(ucci[idx...])) else {
            return nil
        }
        return ChessMove(from: from, to: to)
    }
}
