package com.leongyutrading.lychinesechess.core.service

import com.leongyutrading.lychinesechess.core.model.BoardPos
import com.leongyutrading.lychinesechess.core.model.PieceColor
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.Job
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.delay
import kotlinx.coroutines.isActive
import kotlinx.coroutines.launch
import okhttp3.OkHttpClient
import okhttp3.Request
import okhttp3.Response
import okhttp3.WebSocket
import okhttp3.WebSocketListener
import org.json.JSONArray
import org.json.JSONObject
import java.util.concurrent.TimeUnit

enum class OnlineConnectionState {
    DISCONNECTED, CONNECTING, CONNECTED
}

sealed class OnlineServerEvent {
    data object Connected : OnlineServerEvent()
    data class Disconnected(val reason: String?) : OnlineServerEvent()
    data class RoomCreated(
        val room: String,
        val totalTimeSeconds: Int? = null,
        val moveTimeSeconds: Int? = null
    ) : OnlineServerEvent()
    data class RoomJoined(
        val room: String?,
        val totalTimeSeconds: Int? = null,
        val moveTimeSeconds: Int? = null
    ) : OnlineServerEvent()
    data class OpponentJoined(val name: String?) : OnlineServerEvent()
    data class GameStart(
        val room: String?,
        val redName: String,
        val blackName: String,
        val assignedSide: PieceColor?,
        val totalTimeSeconds: Int? = null,
        val moveTimeSeconds: Int? = null
    ) : OnlineServerEvent()
    data class RemoteMove(val from: BoardPos, val to: BoardPos) : OnlineServerEvent()
    data object UndoRequest : OnlineServerEvent()
    data class UndoResponse(val accepted: Boolean) : OnlineServerEvent()
    data object DrawRequest : OnlineServerEvent()
    data class DrawResponse(val accepted: Boolean) : OnlineServerEvent()
    data object OpponentResigned : OnlineServerEvent()
    data class OpponentTimeout(val loserSide: PieceColor?) : OnlineServerEvent()
    data object RematchRequest : OnlineServerEvent()
    data object RematchAccept : OnlineServerEvent()
    data object OpponentLeft : OnlineServerEvent()
    data class ServerError(val message: String) : OnlineServerEvent()
}

/**
 * OkHttp WebSocket 跨平台联机客户端（25 秒心跳保活，与 iOS 端协议完全对齐）
 */
class OnlineChessClient(
    private val onEvent: (OnlineServerEvent) -> Unit
) {
    private val httpClient = OkHttpClient.Builder()
        .readTimeout(0, TimeUnit.MILLISECONDS)
        .connectTimeout(12, TimeUnit.SECONDS)
        .build()

    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.IO)
    private var webSocket: WebSocket? = null
    private var heartbeatJob: Job? = null
    private var pongTimeoutJob: Job? = null
    @Volatile
    private var isManualDisconnect = false
    @Volatile
    private var isConnected = false

    fun connect() {
        if (webSocket != null) return
        isManualDisconnect = false
        isConnected = false
        val request = Request.Builder().url(WS_ENDPOINT).build()
        webSocket = httpClient.newWebSocket(request, object : WebSocketListener() {
            override fun onOpen(ws: WebSocket, response: Response) {
                if (ws !== webSocket) return
                isConnected = true
                startHeartbeat()
                dispatch(OnlineServerEvent.Connected)
            }

            override fun onMessage(ws: WebSocket, text: String) {
                if (ws !== webSocket) return
                pongTimeoutJob?.cancel()
                pongTimeoutJob = null
                parseMessage(text)
            }

            override fun onClosed(ws: WebSocket, code: Int, reason: String) {
                cleanup(ws, reason.ifEmpty { null })
            }

            override fun onFailure(ws: WebSocket, t: Throwable, response: Response?) {
                cleanup(ws, t.message)
            }
        })
    }

    fun disconnect() {
        isManualDisconnect = true
        isConnected = false
        heartbeatJob?.cancel()
        heartbeatJob = null
        pongTimeoutJob?.cancel()
        pongTimeoutJob = null
        webSocket?.close(1000, "client_disconnect")
        webSocket = null
    }

    /**
     * 前台恢复时主动探活：发送 ping 并在 3 秒内未收到服务端任何帧时判定为半开死连接并触发断线回调
     */
    fun verifyConnection() {
        val ws = webSocket ?: return
        if (!isConnected) return
        pongTimeoutJob?.cancel()
        val sent = ws.send(JSONObject().put("type", "ping").toString())
        if (!sent) {
            cleanup(ws, "send_failed")
            return
        }
        pongTimeoutJob = scope.launch {
            delay(3_000L)
            if (webSocket === ws && isConnected) {
                ws.cancel()
                cleanup(ws, "ping_timeout")
            }
        }
    }

    fun createRoom(
        playerName: String,
        roomCode: String? = null,
        totalTimeSeconds: Int? = null,
        moveTimeSeconds: Int? = null
    ) {
        val obj = JSONObject().put("type", "create_room").put("name", playerName)
        if (!roomCode.isNullOrEmpty()) {
            obj.put("room", roomCode)
        }
        if (totalTimeSeconds != null) {
            obj.put("totalTimeSeconds", totalTimeSeconds)
        }
        if (moveTimeSeconds != null) {
            obj.put("moveTimeSeconds", moveTimeSeconds)
        }
        send(obj)
    }

    fun cancelRoom() {
        send(JSONObject().put("type", "cancel_room"))
    }

    fun sendTimeout() {
        send(JSONObject().put("type", "timeout"))
    }

    fun joinRoom(roomCode: String, playerName: String) {
        send(JSONObject().put("type", "join_room").put("room", roomCode).put("name", playerName))
    }

    fun sendMove(from: BoardPos, to: BoardPos) {
        val obj = JSONObject()
            .put("type", "move")
            .put("from", JSONArray().put(from.row).put(from.col))
            .put("to", JSONArray().put(to.row).put(to.col))
        send(obj)
    }

    fun sendUndoRequest() = send(JSONObject().put("type", "undo_request"))
    fun sendUndoResponse(accepted: Boolean) = send(JSONObject().put("type", "undo_response").put("accepted", accepted))
    fun sendDrawRequest() = send(JSONObject().put("type", "draw_request"))
    fun sendDrawResponse(accepted: Boolean) = send(JSONObject().put("type", "draw_response").put("accepted", accepted))
    fun sendResign() = send(JSONObject().put("type", "resign"))
    fun sendRematchRequest() = send(JSONObject().put("type", "rematch_request"))
    fun sendRematchAccept() = send(JSONObject().put("type", "rematch_accept"))

    private fun send(json: JSONObject) {
        webSocket?.send(json.toString())
    }

    private fun startHeartbeat() {
        heartbeatJob?.cancel()
        heartbeatJob = scope.launch {
            while (isActive) {
                delay(25_000L)
                if (webSocket == null) break
                send(JSONObject().put("type", "ping"))
            }
        }
    }

    private fun cleanup(ws: WebSocket, reason: String?) {
        if (ws !== webSocket) return
        val manual = isManualDisconnect
        isConnected = false
        heartbeatJob?.cancel()
        heartbeatJob = null
        pongTimeoutJob?.cancel()
        pongTimeoutJob = null
        webSocket = null
        if (!manual) {
            dispatch(OnlineServerEvent.Disconnected(reason))
        }
    }

    private fun dispatch(event: OnlineServerEvent) {
        scope.launch(Dispatchers.Main.immediate) {
            onEvent(event)
        }
    }

    private fun optNullableInt(obj: JSONObject, vararg keys: String): Int? {
        for (k in keys) {
            if (obj.has(k) && !obj.isNull(k)) {
                return obj.optInt(k)
            }
        }
        return null
    }

    private fun parseMessage(text: String) {
        try {
            val obj = JSONObject(text)
            when (obj.optString("type")) {
                "pong" -> Unit
                "room_created" -> {
                    val room = obj.optString("room")
                        .ifEmpty { obj.optString("roomId") }
                        .ifEmpty { obj.optString("code") }
                    val totalTime = optNullableInt(obj, "totalTimeSeconds", "total_time_seconds")
                    val moveTime = optNullableInt(obj, "moveTimeSeconds", "move_time_seconds")
                    if (room.isNotEmpty()) dispatch(OnlineServerEvent.RoomCreated(room, totalTime, moveTime))
                }
                "room_joined" -> {
                    val room = obj.optString("room").ifEmpty { obj.optString("roomId") }.ifEmpty { null }
                    val totalTime = optNullableInt(obj, "totalTimeSeconds", "total_time_seconds")
                    val moveTime = optNullableInt(obj, "moveTimeSeconds", "move_time_seconds")
                    dispatch(OnlineServerEvent.RoomJoined(room, totalTime, moveTime))
                }
                "opponent_joined" -> {
                    val name = obj.optString("name")
                        .ifEmpty { obj.optString("opponentName") }
                        .ifEmpty { obj.optString("blackName") }
                        .ifEmpty { null }
                    dispatch(OnlineServerEvent.OpponentJoined(name))
                }
                "game_start" -> {
                    val room = obj.optString("room").ifEmpty { obj.optString("roomId") }.ifEmpty { null }
                    val redName = obj.optString("redName").ifEmpty { obj.optString("red", "红方") }
                    val blackName = obj.optString("blackName").ifEmpty { obj.optString("black", "黑方") }
                    val sideStr = obj.optString("side")
                        .ifEmpty { obj.optString("color") }
                        .ifEmpty { obj.optString("yourSide") }
                        .lowercase()
                    val assignedSide = when (sideStr) {
                        "red" -> PieceColor.RED
                        "black" -> PieceColor.BLACK
                        else -> null
                    }
                    val totalTime = optNullableInt(obj, "totalTimeSeconds", "total_time_seconds")
                    val moveTime = optNullableInt(obj, "moveTimeSeconds", "move_time_seconds")
                    dispatch(OnlineServerEvent.GameStart(room, redName, blackName, assignedSide, totalTime, moveTime))
                }
                "move" -> {
                    val fromArr = obj.optJSONArray("from")
                    val toArr = obj.optJSONArray("to")
                    if (fromArr != null && fromArr.length() == 2 && toArr != null && toArr.length() == 2) {
                        val from = BoardPos(row = fromArr.getInt(0), col = fromArr.getInt(1))
                        val to = BoardPos(row = toArr.getInt(0), col = toArr.getInt(1))
                        if (from.isValid && to.isValid) {
                            dispatch(OnlineServerEvent.RemoteMove(from, to))
                        }
                    }
                }
                "undo_request" -> dispatch(OnlineServerEvent.UndoRequest)
                "undo_response" -> dispatch(OnlineServerEvent.UndoResponse(obj.optBoolean("accepted", false)))
                "draw_request" -> dispatch(OnlineServerEvent.DrawRequest)
                "draw_response" -> dispatch(OnlineServerEvent.DrawResponse(obj.optBoolean("accepted", false)))
                "resign" -> dispatch(OnlineServerEvent.OpponentResigned)
                "timeout" -> {
                    val loserStr = obj.optString("loser").ifEmpty { obj.optString("side") }.lowercase()
                    val loserSide = when (loserStr) {
                        "red" -> PieceColor.RED
                        "black" -> PieceColor.BLACK
                        else -> null
                    }
                    dispatch(OnlineServerEvent.OpponentTimeout(loserSide))
                }
                "rematch_request" -> dispatch(OnlineServerEvent.RematchRequest)
                "rematch_accept" -> dispatch(OnlineServerEvent.RematchAccept)
                "opponent_left" -> dispatch(OnlineServerEvent.OpponentLeft)
                "error" -> {
                    val msg = obj.optString("message").ifEmpty { obj.optString("error", "操作失败，请重试") }
                    dispatch(OnlineServerEvent.ServerError(msg))
                }
            }
        } catch (_: Exception) {
            // 忽略非标准 JSON 帧
        }
    }

    companion object {
        const val WS_ENDPOINT = "wss://yuqk.com/ly/chess/ws"
    }
}
