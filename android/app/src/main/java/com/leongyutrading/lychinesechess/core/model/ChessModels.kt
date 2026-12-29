package com.leongyutrading.lychinesechess.core.model

import kotlin.math.exp

enum class PieceColor {
    RED, BLACK;

    val opposite: PieceColor
        get() = if (this == RED) BLACK else RED

    val displayName: String
        get() = if (this == RED) "红方" else "黑方"

    val shortName: String
        get() = if (this == RED) "红" else "黑"
}

enum class PieceType(val hashIndex: Int) {
    GENERAL(0),
    ADVISOR(1),
    ELEPHANT(2),
    HORSE(3),
    CHARIOT(4),
    CANNON(5),
    PAWN(6);

    fun character(color: PieceColor): String = when (this) {
        GENERAL -> if (color == PieceColor.RED) "帅" else "将"
        ADVISOR -> if (color == PieceColor.RED) "仕" else "士"
        ELEPHANT -> if (color == PieceColor.RED) "相" else "象"
        HORSE -> "马"
        CHARIOT -> "车"
        CANNON -> "炮"
        PAWN -> if (color == PieceColor.RED) "兵" else "卒"
    }

    fun fenChar(color: PieceColor): Char {
        val base = when (this) {
            GENERAL -> 'k'
            ADVISOR -> 'a'
            ELEPHANT -> 'b'
            HORSE -> 'n'
            CHARIOT -> 'r'
            CANNON -> 'c'
            PAWN -> 'p'
        }
        return if (color == PieceColor.RED) base.uppercaseChar() else base
    }

    companion object {
        fun fromFenChar(ch: Char): Piece? {
            val color = if (ch.isUpperCase()) PieceColor.RED else PieceColor.BLACK
            val type = when (ch.lowercaseChar()) {
                'k' -> GENERAL
                'a' -> ADVISOR
                'b', 'e' -> ELEPHANT
                'n', 'h' -> HORSE
                'r' -> CHARIOT
                'c' -> CANNON
                'p' -> PAWN
                else -> return null
            }
            return Piece(type, color)
        }
    }
}

data class Piece(
    val type: PieceType,
    val color: PieceColor
) {
    val character: String get() = type.character(color)
    val fenChar: Char get() = type.fenChar(color)
    val zobristPieceIndex: Int get() = (if (color == PieceColor.RED) 0 else 7) + type.hashIndex
    val drawableName: String
        get() = when (color) {
            PieceColor.RED -> when (type) {
                PieceType.GENERAL -> "piece_red_shuai"
                PieceType.ADVISOR -> "piece_red_shi"
                PieceType.ELEPHANT -> "piece_red_xiang"
                PieceType.CHARIOT -> "piece_red_che"
                PieceType.HORSE -> "piece_red_ma"
                PieceType.CANNON -> "piece_red_pao"
                PieceType.PAWN -> "piece_red_bing"
            }
            PieceColor.BLACK -> when (type) {
                PieceType.GENERAL -> "piece_black_jiang"
                PieceType.ADVISOR -> "piece_black_shi"
                PieceType.ELEPHANT -> "piece_black_xiang"
                PieceType.CHARIOT -> "piece_black_che"
                PieceType.HORSE -> "piece_black_ma"
                PieceType.CANNON -> "piece_black_pao"
                PieceType.PAWN -> "piece_black_zu"
            }
        }
}

/**
 * 9x10 standard board intersection:
 * col (file): 0..8 left-to-right from Red's view
 * row (rank): 0..9 top-to-bottom (0 = Black back rank, 9 = Red back rank)
 */
data class BoardPos(
    val row: Int,
    val col: Int
) {
    val index: Int get() = row * COLS + col
    val isValid: Boolean get() = row in 0 until ROWS && col in 0 until COLS

    fun isInPalace(color: PieceColor): Boolean {
        if (col !in 3..5) return false
        return if (color == PieceColor.RED) row in 7..9 else row in 0..2
    }

    fun isOnHomeSide(color: PieceColor): Boolean =
        if (color == PieceColor.RED) row >= 5 else row <= 4

    fun hasCrossedRiver(color: PieceColor): Boolean = !isOnHomeSide(color)

    val ucciString: String
        get() {
            val fileChar = ('a'.code + col).toChar()
            val ucciRank = 9 - row
            return "$fileChar$ucciRank"
        }

    companion object {
        const val COLS = 9
        const val ROWS = 10
        const val TOTAL_SQUARES = 90

        fun fromIndex(index: Int): BoardPos = BoardPos(row = index / COLS, col = index % COLS)

        fun fromUcci(ucci: String): BoardPos? {
            if (ucci.length != 2) return null
            val c = ucci[0].lowercaseChar().code - 'a'.code
            val rDigit = ucci[1].digitToIntOrNull() ?: return null
            val pos = BoardPos(row = 9 - rDigit, col = c)
            return if (pos.isValid) pos else null
        }
    }
}

data class ChessMove(
    val from: BoardPos,
    val to: BoardPos,
    val capturedPiece: Piece? = null
) {
    val compactKey: Int get() = (from.index shl 7) or to.index
    val ucciNotation: String get() = from.ucciString + to.ucciString

    companion object {
        fun fromUcci(ucci: String): ChessMove? {
            if (ucci.length != 4) return null
            val from = BoardPos.fromUcci(ucci.substring(0, 2)) ?: return null
            val to = BoardPos.fromUcci(ucci.substring(2, 4)) ?: return null
            return ChessMove(from, to)
        }
    }
}

/** 吃子强化动效事件（供棋盘触发 0.52s 放大拍下 + 双层冲击波 + 棋盘微震 + 被吃子退场 + 「吃」字悬停） */
data class CaptureEffectEvent(
    val id: String = java.util.UUID.randomUUID().toString(),
    val fromPosition: BoardPos,
    val position: BoardPos,
    val attackerPiece: Piece,
    val capturedPiece: Piece
)

/** 好友切磋自定义局时与步时配置（0 表示不限时） */
data class OnlineTimeControl(
    val totalTimeSeconds: Int = 600,
    val moveTimeSeconds: Int = 60
) {
    val hasTimeLimit: Boolean get() = totalTimeSeconds > 0 || moveTimeSeconds > 0

    val summaryText: String
        get() {
            if (totalTimeSeconds <= 0 && moveTimeSeconds <= 0) return "不限时对局"
            val totalStr = if (totalTimeSeconds <= 0) "不限局时" else "${totalTimeSeconds / 60}分钟"
            val moveStr = if (moveTimeSeconds <= 0) "不限步时" else "步时${moveTimeSeconds}秒"
            return "$totalStr · $moveStr"
        }

    companion object {
        val TOTAL_PRESETS = listOf(0, 300, 600, 900, 1200)
        val MOVE_PRESETS = listOf(0, 30, 60, 90, 120)

        fun totalLabel(seconds: Int): String = if (seconds <= 0) "不限时" else "${seconds / 60}分"
        fun moveLabel(seconds: Int): String = if (seconds <= 0) "不限时" else "${seconds}秒"
    }
}

enum class AIDifficulty(
    val title: String,
    val subtitle: String,
    val cardDescription: String,
    val winEloDelta: Int,
    val lossEloDelta: Int
) {
    EASY("初级", "入门新手", "适合刚懂规则、练习基本杀法的棋友", 10, -25),
    MEDIUM("中级", "业余进阶", "计算深 3~4 步，攻守兼备，最适合切磋", 25, -15),
    HARD("高级", "挑战高手", "计算深 6~8 层，经典开局，战术敏锐", 45, -5),
    MASTER("大师", "棋坛宗师", "迭代加深 8~10 层，特级大师中残局与开局库", 65, -2);

    val aiDisplayName: String get() = "AI 弈客 · $title"

    companion object {
        fun recommended(elo: Int): AIDifficulty = when {
            elo < 1200 -> EASY
            elo < 1500 -> MEDIUM
            elo < 1750 -> HARD
            else -> MASTER
        }
    }
}

enum class PlayerMatchResult(val shortLabel: String) {
    WIN("胜"),
    LOSS("负"),
    DRAW("和")
}

enum class GameEndReason(val title: String) {
    CHECKMATE("绝杀"),
    STALEMATE("困毙"),
    PERPETUAL_CHECK_LOSS("长将违规 · 判负"),
    TIMEOUT("超时判负"),
    REPETITION_DRAW("重复局面和棋"),
    SIXTY_MOVE_DRAW("自然限着 · 和棋"),
    INSUFFICIENT_MATERIAL_DRAW("死局无攻子 · 和棋"),
    RESIGNATION("认输"),
    AGREED_DRAW("协议求和"),
    OPPONENT_LEFT("对手已离席")
}

sealed class GameStatus {
    data object Playing : GameStatus()
    data class Check(val side: PieceColor) : GameStatus()
    data class Finished(val winner: PieceColor?, val reason: GameEndReason) : GameStatus()

    val isFinished: Boolean get() = this is Finished
}

data class MatchRecord(
    val id: String,
    val timestampMs: Long,
    val difficulty: AIDifficulty,
    val playerSide: PieceColor,
    val result: PlayerMatchResult,
    val endReason: GameEndReason,
    val eloBefore: Int,
    val eloAfter: Int,
    val eloDelta: Int,
    val totalRounds: Int,
    val durationSeconds: Int
)

data class RankTier(
    val title: String,
    val minElo: Int,
    val nextTierTitle: String?,
    val nextTierElo: Int?
) {
    fun progress(elo: Int): Float {
        val next = nextTierElo ?: return 1f
        val span = (next - minElo).coerceAtLeast(1)
        val clamped = (elo - minElo).coerceIn(0, span)
        return clamped.toFloat() / span.toFloat()
    }

    companion object {
        fun forElo(elo: Int): RankTier = when {
            elo < 1150 -> RankTier("新手入门", 800, "业余初级", 1150)
            elo < 1350 -> RankTier("业余初级", 1150, "业余中级", 1350)
            elo < 1550 -> RankTier("业余中级", 1350, "业余高手", 1550)
            elo < 1750 -> RankTier("业余高手", 1550, "棋坛名家", 1750)
            else -> RankTier("棋坛名家", 1750, null, null)
        }

        fun estimatedPercentile(elo: Int): Double {
            val normalized = (elo - 1200).toDouble() / 220.0
            val logistic = 1.0 / (1.0 + exp(-normalized))
            return (logistic * 100.0).coerceIn(5.0, 99.5)
        }
    }
}

fun formatClock(seconds: Int): String {
    val mins = seconds / 60
    val secs = seconds % 60
    return "%02d:%02d".format(mins, secs)
}
