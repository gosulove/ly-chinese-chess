import Foundation

/// 确定性 64 位 Zobrist 哈希表（用于置换表缓存与重复局面判和）
public final class ZobristHash: Sendable {
    public static let shared = ZobristHash()

    /// 14 种棋子（红7 + 黑7）× 90 个棋盘交点
    public let pieceSquareKeys: [[UInt64]]
    /// 轮到黑方走子时异或的键值
    public let blackToMoveKey: UInt64

    private init() {
        var state: UInt64 = 0x5849_414E_4751_4921 // "XIANGQI!" 确定性种子

        @inline(__always)
        func nextRandom() -> UInt64 {
            // SplitMix64 伪随机生成器，跨平台完全确定
            state &+= 0x9E37_79B9_7F4A_7C15
            var z = state
            z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
            z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
            return z ^ (z >> 31)
        }

        var table: [[UInt64]] = []
        table.reserveCapacity(14)
        for _ in 0..<14 {
            var row: [UInt64] = []
            row.reserveCapacity(BoardPosition.totalSquares)
            for _ in 0..<BoardPosition.totalSquares {
                row.append(nextRandom())
            }
            table.append(row)
        }
        self.pieceSquareKeys = table
        self.blackToMoveKey = nextRandom()
    }

    @inlinable
    public func key(for piece: Piece, at squareIndex: Int) -> UInt64 {
        pieceSquareKeys[piece.zobristPieceIndex][squareIndex]
    }
}
