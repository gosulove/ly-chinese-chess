package com.leongyutrading.lychinesechess.core.service

import android.content.Context
import android.content.SharedPreferences
import com.leongyutrading.lychinesechess.core.model.AIDifficulty
import com.leongyutrading.lychinesechess.core.model.GameEndReason
import com.leongyutrading.lychinesechess.core.model.MatchRecord
import com.leongyutrading.lychinesechess.core.model.PieceColor
import com.leongyutrading.lychinesechess.core.model.PlayerMatchResult
import com.leongyutrading.lychinesechess.core.model.RankTier
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import org.json.JSONArray
import org.json.JSONObject
import java.util.UUID

data class DifficultyStats(
    val difficulty: AIDifficulty,
    val wins: Int,
    val losses: Int,
    val draws: Int
) {
    val total: Int get() = wins + losses + draws
    val winRate: Float get() = if (total == 0) 0f else wins.toFloat() / total.toFloat()
    val winRateText: String get() = if (total == 0) "--" else "${((winRate * 100f) + 0.5f).toInt()}%"
}

data class EloTrendPoint(
    val index: Int,
    val elo: Int
)

data class PlayerProfileState(
    val currentElo: Int = INITIAL_ELO,
    val history: List<MatchRecord> = emptyList(),
    val playerNickname: String = "",
    val soundEnabled: Boolean = true,
    val hapticsEnabled: Boolean = true
) {
    val hasConfiguredNickname: Boolean get() = playerNickname.isNotEmpty()
    val displayNickname: String get() = playerNickname.ifEmpty { "棋友" }
    val rankTier: RankTier get() = RankTier.forElo(currentElo)
    val totalGames: Int get() = history.size
    val totalWins: Int get() = history.count { it.result == PlayerMatchResult.WIN }
    val totalLosses: Int get() = history.count { it.result == PlayerMatchResult.LOSS }
    val totalDraws: Int get() = history.count { it.result == PlayerMatchResult.DRAW }
    val overallWinRate: Double get() = if (totalGames == 0) 0.0 else totalWins.toDouble() / totalGames.toDouble()
    val overallWinRateText: String get() = if (totalGames == 0) "0.0%" else "%.1f%%".format(overallWinRate * 100.0)

    fun statsFor(difficulty: AIDifficulty): DifficultyStats {
        val list = history.filter { it.difficulty == difficulty }
        return DifficultyStats(
            difficulty = difficulty,
            wins = list.count { it.result == PlayerMatchResult.WIN },
            losses = list.count { it.result == PlayerMatchResult.LOSS },
            draws = list.count { it.result == PlayerMatchResult.DRAW }
        )
    }

    fun recentEloTrend(limit: Int = 15): List<EloTrendPoint> {
        val chronological = history.reversed()
        if (chronological.isEmpty()) {
            return listOf(EloTrendPoint(1, currentElo))
        }
        val slice = chronological.takeLast(limit)
        val points = ArrayList<EloTrendPoint>(slice.size + 1)
        if (slice.size < limit) {
            points.add(EloTrendPoint(1, slice.first().eloBefore))
            slice.forEachIndexed { idx, rec ->
                points.add(EloTrendPoint(idx + 2, rec.eloAfter))
            }
        } else {
            slice.forEachIndexed { idx, rec ->
                points.add(EloTrendPoint(idx + 1, rec.eloAfter))
            }
        }
        return points
    }

    companion object {
        const val INITIAL_ELO = 1200
    }
}

class RatingStore(context: Context) {
    private val prefs: SharedPreferences =
        context.applicationContext.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)

    private val _state = MutableStateFlow(loadInitialState())
    val state: StateFlow<PlayerProfileState> = _state.asStateFlow()

    fun saveInitialNickname(raw: String): Boolean {
        val trimmed = raw.trim()
        if (trimmed.isEmpty() || trimmed.length > 8) return false
        prefs.edit().putString(KEY_NICKNAME, trimmed).apply()
        _state.value = _state.value.copy(playerNickname = trimmed)
        return true
    }

    fun toggleSound() {
        val next = !_state.value.soundEnabled
        _state.value = _state.value.copy(soundEnabled = next)
        persistProfile(_state.value)
    }

    fun recordMatch(
        difficulty: AIDifficulty,
        playerSide: PieceColor,
        result: PlayerMatchResult,
        endReason: GameEndReason,
        totalRounds: Int,
        durationSeconds: Int
    ): MatchRecord {
        val cur = _state.value
        val before = cur.currentElo
        val delta = eloDelta(difficulty, result)
        val after = (before + delta).coerceAtLeast(100)

        val record = MatchRecord(
            id = UUID.randomUUID().toString(),
            timestampMs = System.currentTimeMillis(),
            difficulty = difficulty,
            playerSide = playerSide,
            result = result,
            endReason = endReason,
            eloBefore = before,
            eloAfter = after,
            eloDelta = after - before,
            totalRounds = totalRounds.coerceAtLeast(1),
            durationSeconds = durationSeconds.coerceAtLeast(1)
        )

        val updatedHistory = (listOf(record) + cur.history).take(200)
        val updated = cur.copy(currentElo = after, history = updatedHistory)
        _state.value = updated
        persistProfile(updated)
        return record
    }

    private fun loadInitialState(): PlayerProfileState {
        val nick = (prefs.getString(KEY_NICKNAME, "") ?: "").trim().take(8)
        val rawJson = prefs.getString(KEY_PROFILE_JSON, null)
            ?: return PlayerProfileState(playerNickname = nick)

        return try {
            val obj = JSONObject(rawJson)
            val elo = obj.optInt("currentElo", PlayerProfileState.INITIAL_ELO)
            val sound = obj.optBoolean("soundEnabled", true)
            val haptics = obj.optBoolean("hapticsEnabled", true)
            val arr = obj.optJSONArray("history") ?: JSONArray()
            val list = ArrayList<MatchRecord>(arr.length())
            for (i in 0 until arr.length()) {
                val item = arr.getJSONObject(i)
                list.add(
                    MatchRecord(
                        id = item.optString("id", UUID.randomUUID().toString()),
                        timestampMs = item.optLong("timestampMs", System.currentTimeMillis()),
                        difficulty = AIDifficulty.valueOf(item.optString("difficulty", "MEDIUM")),
                        playerSide = PieceColor.valueOf(item.optString("playerSide", "RED")),
                        result = PlayerMatchResult.valueOf(item.optString("result", "DRAW")),
                        endReason = GameEndReason.valueOf(item.optString("endReason", "CHECKMATE")),
                        eloBefore = item.optInt("eloBefore", 1200),
                        eloAfter = item.optInt("eloAfter", 1200),
                        eloDelta = item.optInt("eloDelta", 0),
                        totalRounds = item.optInt("totalRounds", 1),
                        durationSeconds = item.optInt("durationSeconds", 1)
                    )
                )
            }
            PlayerProfileState(
                currentElo = elo,
                history = list,
                playerNickname = nick,
                soundEnabled = sound,
                hapticsEnabled = haptics
            )
        } catch (_: Exception) {
            PlayerProfileState(playerNickname = nick)
        }
    }

    private fun persistProfile(state: PlayerProfileState) {
        val obj = JSONObject().apply {
            put("currentElo", state.currentElo)
            put("soundEnabled", state.soundEnabled)
            put("hapticsEnabled", state.hapticsEnabled)
            val arr = JSONArray()
            for (r in state.history) {
                arr.put(
                    JSONObject().apply {
                        put("id", r.id)
                        put("timestampMs", r.timestampMs)
                        put("difficulty", r.difficulty.name)
                        put("playerSide", r.playerSide.name)
                        put("result", r.result.name)
                        put("endReason", r.endReason.name)
                        put("eloBefore", r.eloBefore)
                        put("eloAfter", r.eloAfter)
                        put("eloDelta", r.eloDelta)
                        put("totalRounds", r.totalRounds)
                        put("durationSeconds", r.durationSeconds)
                    }
                )
            }
            put("history", arr)
        }
        prefs.edit().putString(KEY_PROFILE_JSON, obj.toString()).apply()
    }

    companion object {
        private const val PREFS_NAME = "ly_chinese_chess_prefs"
        private const val KEY_PROFILE_JSON = "player_profile_v1"
        private const val KEY_NICKNAME = "player_nickname_v1"

        fun eloDelta(difficulty: AIDifficulty, result: PlayerMatchResult): Int = when (result) {
            PlayerMatchResult.WIN -> difficulty.winEloDelta
            PlayerMatchResult.LOSS -> difficulty.lossEloDelta
            PlayerMatchResult.DRAW -> 0
        }
    }
}
