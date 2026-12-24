import Foundation

/// 第二阶段跨平台联机（wss://yuqk.com/ly/chess/ws）及 Android 移植复用的解耦走子协议。
/// 棋盘引擎与 UI 通过该 JSON 协议解耦，后续接入 WebSocket 联机无需重构规则与棋盘渲染层。
public enum XiangqiNetworkConfig {
    public static let defaultWebSocketEndpoint = "wss://yuqk.com/ly/chess/ws"
    public static let protocolVersion = 1
}

/// 跨平台统一坐标载荷（x: 0...8，y: 0...9，黑方底线 y=0，红方底线 y=9）
public struct CoordinatePayload: Codable, Equatable, Sendable {
    public let x: Int
    public let y: Int

    public init(x: Int, y: Int) {
        self.x = x
        self.y = y
    }

    public init(position: BoardPosition) {
        self.x = position.file
        self.y = position.rank
    }

    public var boardPosition: BoardPosition {
        BoardPosition(file: x, rank: y)
    }
}

/// 跨平台走子 JSON 消息结构
public struct MoveProtocolMessage: Codable, Equatable, Sendable {
    public let version: Int
    public let type: String          // "move" | "resign" | "sync" | "undo_request"
    public let gameId: String
    public let moveNumber: Int
    public let side: PieceColor
    public let from: CoordinatePayload
    public let to: CoordinatePayload
    public let ucci: String
    public let fenAfter: String
    public let timestampMs: Int64

    public init(
        gameId: String,
        moveNumber: Int,
        side: PieceColor,
        move: ChessMove,
        fenAfter: String,
        timestampMs: Int64 = Int64(Date().timeIntervalSince1970 * 1000)
    ) {
        self.version = XiangqiNetworkConfig.protocolVersion
        self.type = "move"
        self.gameId = gameId
        self.moveNumber = moveNumber
        self.side = side
        self.from = CoordinatePayload(position: move.from)
        self.to = CoordinatePayload(position: move.to)
        self.ucci = move.ucciNotation
        self.fenAfter = fenAfter
        self.timestampMs = timestampMs
    }

    public func toJSONString() throws -> String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        let data = try encoder.encode(self)
        return String(decoding: data, as: UTF8.self)
    }

    public static func fromJSONString(_ json: String) throws -> MoveProtocolMessage {
        let data = Data(json.utf8)
        return try JSONDecoder().decode(MoveProtocolMessage.self, from: data)
    }
}

/// 抽象对手提供者协议：第一阶段由本地 AI 实现，第二阶段可无缝替换为 WebSocket 远端对手
public protocol OpponentMoveProvider: Sendable {
    func requestMove(for board: XiangqiBoard) async -> AISearchResult?
}
