package com.leongyutrading.lychinesechess.core.service

import android.content.Context
import android.media.AudioAttributes
import android.media.AudioFormat
import android.media.AudioTrack
import android.os.Build
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.launch
import kotlin.math.PI
import kotlin.math.exp
import kotlin.math.sin

class SoundHapticManager(context: Context) {
    enum class Effect {
        SELECT, MOVE, CAPTURE, CHECK, VICTORY, DEFEAT
    }

    private val appContext = context.applicationContext
    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.IO)
    private val buffers: Map<Effect, ShortArray> = mapOf(
        Effect.SELECT to synthesizeWoodTap(0.045, 680.0, 0.35, false),
        Effect.MOVE to synthesizeWoodTap(0.095, 420.0, 0.82, false),
        Effect.CAPTURE to synthesizeWoodTap(0.135, 330.0, 0.95, true),
        Effect.CHECK to synthesizeCheckChime(),
        Effect.VICTORY to synthesizeArpeggio(doubleArrayOf(523.25, 659.25, 783.99, 1046.50), 0.085),
        Effect.DEFEAT to synthesizeArpeggio(doubleArrayOf(440.0, 392.0, 329.63), 0.12)
    )

    fun play(effect: Effect, soundEnabled: Boolean, hapticsEnabled: Boolean) {
        if (soundEnabled) {
            playPcm(buffers[effect])
        }
        if (hapticsEnabled) {
            triggerHaptic(effect)
        }
    }

    private fun playPcm(samples: ShortArray?) {
        if (samples == null) return
        scope.launch {
            try {
                val byteCount = samples.size * 2
                val minBuf = AudioTrack.getMinBufferSize(
                    SAMPLE_RATE,
                    AudioFormat.CHANNEL_OUT_MONO,
                    AudioFormat.ENCODING_PCM_16BIT
                )
                val track = AudioTrack.Builder()
                    .setAudioAttributes(
                        AudioAttributes.Builder()
                            .setUsage(AudioAttributes.USAGE_GAME)
                            .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                            .build()
                    )
                    .setAudioFormat(
                        AudioFormat.Builder()
                            .setEncoding(AudioFormat.ENCODING_PCM_16BIT)
                            .setSampleRate(SAMPLE_RATE)
                            .setChannelMask(AudioFormat.CHANNEL_OUT_MONO)
                            .build()
                    )
                    .setBufferSizeInBytes(maxOf(byteCount, minBuf))
                    .setTransferMode(AudioTrack.MODE_STATIC)
                    .build()

                track.write(samples, 0, samples.size)
                track.play()
                val durationMs = (samples.size * 1000L / SAMPLE_RATE) + 80L
                Thread.sleep(durationMs)
                track.stop()
                track.release()
            } catch (_: Exception) {
                // 静默忽略部分设备音频通道异常
            }
        }
    }

    @Suppress("DEPRECATION")
    private fun triggerHaptic(effect: Effect) {
        try {
            val vibrator: Vibrator? = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                val mgr = appContext.getSystemService(Context.VIBRATOR_MANAGER_SERVICE) as? VibratorManager
                mgr?.defaultVibrator
            } else {
                appContext.getSystemService(Context.VIBRATOR_SERVICE) as? Vibrator
            }
            if (vibrator == null || !vibrator.hasVibrator()) return

            val (durationMs, amplitude) = when (effect) {
                Effect.SELECT -> 12L to 65
                Effect.MOVE -> 22L to 120
                Effect.CAPTURE -> 35L to 190
                Effect.CHECK -> 65L to 235
                Effect.VICTORY -> 45L to 170
                Effect.DEFEAT -> 40L to 150
            }
            vibrator.vibrate(VibrationEffect.createOneShot(durationMs, amplitude))
        } catch (_: Exception) {
            // 忽略无震动马达设备异常
        }
    }

    private fun synthesizeWoodTap(duration: Double, baseFreq: Double, gain: Double, doubleKnock: Boolean): ShortArray {
        val total = (SAMPLE_RATE * duration).toInt()
        val out = ShortArray(total)
        var rng = 0x12345678L

        fun nextNoise(): Double {
            rng = (rng * 1664525L + 1013904223L) and 0xFFFFFFFFL
            return ((rng ushr 16).toDouble() / 65535.0) * 2.0 - 1.0
        }

        for (i in 0 until total) {
            val t = i.toDouble() / SAMPLE_RATE
            val env = exp(-t * 48.0)
            val knock = sin(2.0 * PI * baseFreq * t) * 0.58 +
                sin(2.0 * PI * baseFreq * 2.18 * t) * 0.28 +
                sin(2.0 * PI * baseFreq * 3.45 * t) * 0.14
            val click = nextNoise() * exp(-t * 260.0) * 0.42
            var v = (knock * env + click) * gain

            if (doubleKnock && t >= 0.022) {
                val t2 = t - 0.022
                val env2 = exp(-t2 * 40.0)
                val k2 = sin(2.0 * PI * baseFreq * 0.88 * t2) * 0.65 +
                    sin(2.0 * PI * baseFreq * 1.92 * t2) * 0.30
                val c2 = nextNoise() * exp(-t2 * 220.0) * 0.32
                v += (k2 * env2 + c2) * gain * 0.72
            }
            out[i] = (v.coerceIn(-1.0, 1.0) * Short.MAX_VALUE).toInt().toShort()
        }
        return out
    }

    private fun synthesizeCheckChime(): ShortArray {
        val total = (SAMPLE_RATE * 0.34).toInt()
        val out = ShortArray(total)
        for (i in 0 until total) {
            val t = i.toDouble() / SAMPLE_RATE
            val t1 = (sin(2.0 * PI * 740.0 * t) * 0.55 + sin(2.0 * PI * 1480.0 * t) * 0.22) * exp(-t * 14.0) * 0.72
            var v = t1
            if (t >= 0.095) {
                val t2 = t - 0.095
                v += (sin(2.0 * PI * 987.77 * t2) * 0.6 + sin(2.0 * PI * 1975.5 * t2) * 0.18) * exp(-t2 * 12.0) * 0.75
            }
            out[i] = (v.coerceIn(-1.0, 1.0) * Short.MAX_VALUE).toInt().toShort()
        }
        return out
    }

    private fun synthesizeArpeggio(freqs: DoubleArray, step: Double): ShortArray {
        val duration = freqs.size * step + 0.35
        val total = (SAMPLE_RATE * duration).toInt()
        val out = ShortArray(total)
        for (i in 0 until total) {
            val t = i.toDouble() / SAMPLE_RATE
            var sum = 0.0
            for (idx in freqs.indices) {
                val start = idx * step
                if (t >= start) {
                    val dt = t - start
                    val env = minOf(1.0, dt / 0.008) * exp(-dt * 7.5)
                    val note = sin(2.0 * PI * freqs[idx] * dt) * 0.65 +
                        sin(2.0 * PI * freqs[idx] * 2.0 * dt) * 0.25 +
                        sin(2.0 * PI * freqs[idx] * 3.0 * dt) * 0.10
                    sum += note * env * 0.42
                }
            }
            out[i] = (sum.coerceIn(-1.0, 1.0) * Short.MAX_VALUE).toInt().toShort()
        }
        return out
    }

    companion object {
        private const val SAMPLE_RATE = 44_100
    }
}
