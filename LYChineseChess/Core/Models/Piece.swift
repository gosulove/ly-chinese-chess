import Foundation

/// 执子阵营
public enum PieceColor: String, Codable, CaseIterable, Sendable, Hashable {
    case red
    case black

    public var opposite: PieceColor {
        self == .red ? .black : .red
    }

    public var displayName: String {
        self == .red ? "红方" : "黑方"
    }

    public var shortName: String {
        self == .red ? "红" : "黑"
    }
}

/// 棋子类型
public enum PieceType: String, Codable, CaseIterable, Sendable, Hashable {
    case general   // 帅 / 将
    case advisor   // 仕 / 士
    case elephant  // 相 / 象
    case horse     // 马
    case chariot   // 车
    case cannon    // 炮
    case pawn      // 兵 / 卒

    /// 简体中文标准棋子汉字
    public func character(for color: PieceColor) -> String {
        switch (self, color) {
        case (.general, .red):   return "帅"
        case (.general, .black): return "将"
        case (.advisor, .red):   return "仕"
        case (.advisor, .black): return "士"
        case (.elephant, .red):  return "相"
        case (.elephant, .black):return "象"
        case (.horse, _):        return "马"
        case (.chariot, _):      return "车"
        case (.cannon, _):       return "炮"
        case (.pawn, .red):      return "兵"
        case (.pawn, .black):    return "卒"
        }
    }

    /// FEN 单字符编码（红方大写，黑方小写）
    public func fenChar(for color: PieceColor) -> Character {
        let base: Character
        switch self {
        case .general:  base = "k"
        case .advisor:  base = "a"
        case .elephant: base = "b"
        case .horse:    base = "n"
        case .chariot:  base = "r"
        case .cannon:   base = "c"
        case .pawn:     base = "p"
        }
        return color == .red ? Character(base.uppercased()) : base
    }

    public static func from(fenChar: Character) -> Piece? {
        let isRed = fenChar.isUppercase
        let color: PieceColor = isRed ? .red : .black
        switch fenChar.lowercased() {
        case "k": return Piece(type: .general, color: color)
        case "a": return Piece(type: .advisor, color: color)
        case "b", "e": return Piece(type: .elephant, color: color)
        case "n", "h": return Piece(type: .horse, color: color)
        case "r": return Piece(type: .chariot, color: color)
        case "c": return Piece(type: .cannon, color: color)
        case "p": return Piece(type: .pawn, color: color)
        default: return nil
        }
    }

    /// Zobrist 哈希索引（0...6）
    public var hashIndex: Int {
        switch self {
        case .general:  return 0
        case .advisor:  return 1
        case .elephant: return 2
        case .horse:    return 3
        case .chariot:  return 4
        case .cannon:   return 5
        case .pawn:     return 6
        }
    }
}

/// 棋子值类型
public struct Piece: Equatable, Hashable, Codable, Sendable {
    public let type: PieceType
    public let color: PieceColor

    public init(type: PieceType, color: PieceColor) {
        self.type = type
        self.color = color
    }

    public var character: String {
        type.character(for: color)
    }

    public var fenChar: Character {
        type.fenChar(for: color)
    }

    /// Zobrist 组合索引（0...13）
    public var zobristPieceIndex: Int {
        (color == .red ? 0 : 7) + type.hashIndex
    }

    /// 对应 Assets.xcassets 中的高清 2.5D 实木棋子切图名
    public var assetName: String {
        switch (color, type) {
        case (.red, .general):   return "piece_red_shuai"
        case (.red, .advisor):   return "piece_red_shi"
        case (.red, .elephant):  return "piece_red_xiang"
        case (.red, .chariot):   return "piece_red_che"
        case (.red, .horse):     return "piece_red_ma"
        case (.red, .cannon):    return "piece_red_pao"
        case (.red, .pawn):      return "piece_red_bing"
        case (.black, .general): return "piece_black_jiang"
        case (.black, .advisor): return "piece_black_shi"
        case (.black, .elephant):return "piece_black_xiang"
        case (.black, .chariot): return "piece_black_che"
        case (.black, .horse):   return "piece_black_ma"
        case (.black, .cannon):  return "piece_black_pao"
        case (.black, .pawn):    return "piece_black_zu"
        }
    }
}
