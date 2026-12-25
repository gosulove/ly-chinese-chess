import Foundation

/// 联机连接状态
public enum OnlineConnectionState: Equatable, Sendable {
    case disconnected
    case connecting
    case connected

    public var badgeText: String {
        switch self {
        case .connected:    return "已连接"
        case .connecting:   return "连接中..."
        case .disconnected: return "未连接"
        }
    }
}

/// 跨平台联机服务端下发事件
public enum OnlineServerEvent: Equatable, Sendable {
    case connected
    case disconnected(String?)
    case roomCreated(room: String, totalTimeSeconds: Int?, moveTimeSeconds: Int?)
    case roomJoined(room: String?, totalTimeSeconds: Int?, moveTimeSeconds: Int?)
    case opponentJoined(name: String?)
    case gameStart(room: String?, redName: String, blackName: String, assignedSide: PieceColor?, totalTimeSeconds: Int?, moveTimeSeconds: Int?)
    case remoteMove(from: BoardPosition, to: BoardPosition)
    case undoRequest
    case undoResponse(accepted: Bool)
    case drawRequest
    case drawResponse(accepted: Bool)
    case opponentResigned
    case opponentTimeout(loserSide: PieceColor?)
    case rematchRequest
    case rematchAccept
    case opponentLeft
    case serverError(String)
}

/// 原生 URLSessionWebSocketTask 跨平台联机客户端（25s 心跳保活，对接 wss://yuqk.com/ly/chess/ws）
@MainActor
public final class OnlineChessClient: NSObject {
    public var onEvent: ((OnlineServerEvent) -> Void)?

    private let endpointURL = URL(string: XiangqiNetworkConfig.defaultWebSocketEndpoint)!
    private var session: URLSession?
    private var webSocketTask: URLSessionWebSocketTask?
    private var heartbeatTask: Task<Void, Never>?
    private var pongTimeoutTask: Task<Void, Never>?
    private var receiveTask: Task<Void, Never>?
    private var isManualDisconnect = false
    private var isConnected = false

    public override init() {
        super.init()
    }

    public func connect() {
        guard webSocketTask == nil else { return }
        isManualDisconnect = false

        let config = URLSessionConfiguration.default
        config.waitsForConnectivity = true
        let newSession = URLSession(configuration: config, delegate: self, delegateQueue: nil)
        let task = newSession.webSocketTask(with: endpointURL)
        self.session = newSession
        self.webSocketTask = task
        task.resume()
        startReceiving(on: task)
    }

    public func disconnect() {
        isManualDisconnect = true
        isConnected = false
        heartbeatTask?.cancel()
        heartbeatTask = nil
        pongTimeoutTask?.cancel()
        pongTimeoutTask = nil
        receiveTask?.cancel()
        receiveTask = nil
        webSocketTask?.cancel(with: .normalClosure, reason: nil)
        webSocketTask = nil
        session?.invalidateAndCancel()
        session = nil
    }

    /// 前台恢复时主动探活：发送 ping 并在 3 秒内未收到服务端响应时判定为半开死连接并触发断线回调
    public func verifyConnection() {
        guard isConnected, let task = webSocketTask else { return }
        pongTimeoutTask?.cancel()
        sendJSON(["type": "ping"])
        pongTimeoutTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 3_000_000_000)
            guard !Task.isCancelled, let self, self.webSocketTask === task else { return }
            self.handleConnectionClosed(for: task, reason: "ping_timeout")
        }
    }

    // MARK: - 发送协议消息

    public func createRoom(
        playerName: String,
        roomCode: String? = nil,
        totalTimeSeconds: Int? = nil,
        moveTimeSeconds: Int? = nil
    ) {
        var payload: [String: Any] = ["type": "create_room", "name": playerName]
        if let roomCode, !roomCode.isEmpty {
            payload["room"] = roomCode
        }
        if let totalTimeSeconds {
            payload["totalTimeSeconds"] = totalTimeSeconds
        }
        if let moveTimeSeconds {
            payload["moveTimeSeconds"] = moveTimeSeconds
        }
        sendJSON(payload)
    }

    public func cancelRoom() {
        sendJSON(["type": "cancel_room"])
    }

    public func sendTimeout() {
        sendJSON(["type": "timeout"])
    }

    public func joinRoom(roomCode: String, playerName: String) {
        sendJSON(["type": "join_room", "room": roomCode, "name": playerName])
    }

    public func sendMove(from: BoardPosition, to: BoardPosition) {
        // 统一跨平台坐标：[row(rank 0...9), col(file 0...8)]
        sendJSON([
            "type": "move",
            "from": [from.rank, from.file],
            "to": [to.rank, to.file]
        ])
    }

    public func sendUndoRequest() {
        sendJSON(["type": "undo_request"])
    }

    public func sendUndoResponse(accepted: Bool) {
        sendJSON(["type": "undo_response", "accepted": accepted])
    }

    public func sendDrawRequest() {
        sendJSON(["type": "draw_request"])
    }

    public func sendDrawResponse(accepted: Bool) {
        sendJSON(["type": "draw_response", "accepted": accepted])
    }

    public func sendResign() {
        sendJSON(["type": "resign"])
    }

    public func sendRematchRequest() {
        sendJSON(["type": "rematch_request"])
    }

    public func sendRematchAccept() {
        sendJSON(["type": "rematch_accept"])
    }

    public func sendJSON(_ payload: [String: Any]) {
        guard let task = webSocketTask,
              let data = try? JSONSerialization.data(withJSONObject: payload),
              let text = String(data: data, encoding: .utf8) else {
            return
        }
        task.send(.string(text)) { [weak self] error in
            if let error {
                Task { @MainActor [weak self] in
                    self?.handleConnectionClosed(for: task, reason: error.localizedDescription)
                }
            }
        }
    }

    // MARK: - 心跳与接收循环

    private func startHeartbeat() {
        heartbeatTask?.cancel()
        heartbeatTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 25_000_000_000)
                guard !Task.isCancelled, let self, self.isConnected else { break }
                self.sendJSON(["type": "ping"])
            }
        }
    }

    private func startReceiving(on task: URLSessionWebSocketTask) {
        receiveTask?.cancel()
        receiveTask = Task { [weak self] in
            while !Task.isCancelled {
                do {
                    let message = try await task.receive()
                    guard !Task.isCancelled, let self else { break }
                    switch message {
                    case .string(let text):
                        self.handleIncomingText(text)
                    case .data(let data):
                        if let text = String(data: data, encoding: .utf8) {
                            self.handleIncomingText(text)
                        }
                    @unknown default:
                        break
                    }
                } catch {
                    guard !Task.isCancelled else { break }
                    self?.handleConnectionClosed(for: task, reason: error.localizedDescription)
                    break
                }
            }
        }
    }

    private func handleConnectionClosed(for task: URLSessionWebSocketTask, reason: String?) {
        guard self.webSocketTask === task else { return }
        let wasManual = isManualDisconnect
        isConnected = false
        heartbeatTask?.cancel()
        heartbeatTask = nil
        pongTimeoutTask?.cancel()
        pongTimeoutTask = nil
        receiveTask?.cancel()
        receiveTask = nil
        webSocketTask?.cancel(with: .goingAway, reason: nil)
        webSocketTask = nil
        session?.invalidateAndCancel()
        session = nil
        if !wasManual {
            onEvent?(.disconnected(reason))
        }
    }

    // MARK: - JSON 协议解析（与 Android 端保持完全一致）

    private func optInt(in dict: [String: Any], keys: [String]) -> Int? {
        for key in keys {
            if let num = dict[key] as? NSNumber {
                return num.intValue
            }
            if let str = dict[key] as? String, let val = Int(str) {
                return val
            }
        }
        return nil
    }

    private func handleIncomingText(_ text: String) {
        pongTimeoutTask?.cancel()
        pongTimeoutTask = nil

        guard let data = text.data(using: .utf8),
              let dict = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any],
              let type = dict["type"] as? String else {
            return
        }

        switch type {
        case "pong":
            break

        case "room_created":
            let room = (dict["room"] as? String)
                ?? (dict["roomId"] as? String)
                ?? (dict["code"] as? String)
                ?? ""
            let totalTime = optInt(in: dict, keys: ["totalTimeSeconds", "total_time_seconds"])
            let moveTime = optInt(in: dict, keys: ["moveTimeSeconds", "move_time_seconds"])
            if !room.isEmpty {
                onEvent?(.roomCreated(room: room, totalTimeSeconds: totalTime, moveTimeSeconds: moveTime))
            }

        case "room_joined":
            let room = (dict["room"] as? String) ?? (dict["roomId"] as? String)
            let totalTime = optInt(in: dict, keys: ["totalTimeSeconds", "total_time_seconds"])
            let moveTime = optInt(in: dict, keys: ["moveTimeSeconds", "move_time_seconds"])
            onEvent?(.roomJoined(room: room, totalTimeSeconds: totalTime, moveTimeSeconds: moveTime))

        case "opponent_joined":
            let name = (dict["name"] as? String)
                ?? (dict["opponentName"] as? String)
                ?? (dict["blackName"] as? String)
            onEvent?(.opponentJoined(name: name))

        case "game_start":
            let room = (dict["room"] as? String) ?? (dict["roomId"] as? String)
            let redName = (dict["redName"] as? String) ?? (dict["red"] as? String) ?? "红方"
            let blackName = (dict["blackName"] as? String) ?? (dict["black"] as? String) ?? "黑方"
            let sideRaw = (dict["side"] as? String) ?? (dict["color"] as? String) ?? (dict["yourSide"] as? String)
            let assignedSide: PieceColor?
            if sideRaw?.lowercased() == "red" {
                assignedSide = .red
            } else if sideRaw?.lowercased() == "black" {
                assignedSide = .black
            } else {
                assignedSide = nil
            }
            let totalTime = optInt(in: dict, keys: ["totalTimeSeconds", "total_time_seconds"])
            let moveTime = optInt(in: dict, keys: ["moveTimeSeconds", "move_time_seconds"])
            onEvent?(.gameStart(
                room: room,
                redName: redName,
                blackName: blackName,
                assignedSide: assignedSide,
                totalTimeSeconds: totalTime,
                moveTimeSeconds: moveTime
            ))

        case "move":
            if let fromArr = dict["from"] as? [Int], fromArr.count == 2,
               let toArr = dict["to"] as? [Int], toArr.count == 2 {
                let fromPos = BoardPosition(file: fromArr[1], rank: fromArr[0])
                let toPos = BoardPosition(file: toArr[1], rank: toArr[0])
                if fromPos.isValid && toPos.isValid {
                    onEvent?(.remoteMove(from: fromPos, to: toPos))
                }
            }

        case "undo_request":
            onEvent?(.undoRequest)

        case "undo_response":
            let accepted = (dict["accepted"] as? Bool) ?? false
            onEvent?(.undoResponse(accepted: accepted))

        case "draw_request":
            onEvent?(.drawRequest)

        case "draw_response":
            let accepted = (dict["accepted"] as? Bool) ?? false
            onEvent?(.drawResponse(accepted: accepted))

        case "resign":
            onEvent?(.opponentResigned)

        case "timeout":
            let loserRaw = (dict["loser"] as? String) ?? (dict["side"] as? String)
            let loserSide: PieceColor?
            if loserRaw?.lowercased() == "red" {
                loserSide = .red
            } else if loserRaw?.lowercased() == "black" {
                loserSide = .black
            } else {
                loserSide = nil
            }
            onEvent?(.opponentTimeout(loserSide: loserSide))

        case "rematch_request":
            onEvent?(.rematchRequest)

        case "rematch_accept":
            onEvent?(.rematchAccept)

        case "opponent_left":
            onEvent?(.opponentLeft)

        case "error":
            let msg = (dict["message"] as? String) ?? (dict["error"] as? String) ?? "操作失败，请重试"
            onEvent?(.serverError(msg))

        default:
            break
        }
    }
}

extension OnlineChessClient: URLSessionWebSocketDelegate {
    nonisolated public func urlSession(
        _ session: URLSession,
        webSocketTask: URLSessionWebSocketTask,
        didOpenWithProtocol protocol: String?
    ) {
        Task { @MainActor [weak self] in
            guard let self, self.webSocketTask === webSocketTask else { return }
            self.isConnected = true
            self.startHeartbeat()
            self.onEvent?(.connected)
        }
    }

    nonisolated public func urlSession(
        _ session: URLSession,
        webSocketTask: URLSessionWebSocketTask,
        didCloseWith closeCode: URLSessionWebSocketTask.CloseCode,
        reason: Data?
    ) {
        Task { @MainActor [weak self] in
            guard let self, self.webSocketTask === webSocketTask else { return }
            self.handleConnectionClosed(for: webSocketTask, reason: nil)
        }
    }
}
