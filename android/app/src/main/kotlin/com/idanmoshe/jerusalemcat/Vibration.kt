package com.idanmoshe.jerusalemcat

import android.content.Context
import android.os.Build
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager
import android.provider.Settings
import kotlin.math.PI
import kotlin.math.abs
import kotlin.math.roundToLong
import kotlin.math.sin

/**
 * The hand's part of Feel.swift (plan step 4.7): a tap has a strength and a
 * sharpness there; here it is a length and, where the phone can, an amplitude.
 * Without strength control only short taps are made, and no purr: a purr at
 * full strength is not a purr. A phone with vibration switched off in its
 * settings is left alone.
 */
class Buzz(context: Context) {
    private val resolver = context.contentResolver
    private val vibrator: Vibrator? = if (Build.VERSION.SDK_INT >= 31) {
        (context.getSystemService(Context.VIBRATOR_MANAGER_SERVICE) as? VibratorManager)?.defaultVibrator
    } else {
        @Suppress("DEPRECATION")
        context.getSystemService(Context.VIBRATOR_SERVICE) as? Vibrator
    }
    private var checkedAt = 0L
    private var allowed = false
    private var purring = false

    private fun allowed(): Boolean {
        val now = System.currentTimeMillis()
        if (now - checkedAt > 1000) {
            checkedAt = now
            allowed = vibrator?.hasVibrator() == true &&
                Settings.System.getInt(resolver, Settings.System.HAPTIC_FEEDBACK_ENABLED, 1) != 0
        }
        return allowed
    }

    fun tap(strength: Float, sharp: Float) {
        if (!allowed()) return
        val (length, amplitude) = beat(strength, sharp)
        vibrator?.vibrate(effect(length, amplitude))
    }

    /** Two beats, the second stronger, as when a kitten is found. */
    fun twice() {
        if (!allowed()) return
        val first = beat(0.6f, 0.4f)
        val second = beat(0.9f, 0.5f)
        val timings = longArrayOf(0, first.first, 110, second.first)
        val amplitudes = intArrayOf(0, amplitude(first.second), 0, amplitude(second.second))
        vibrator?.vibrate(VibrationEffect.createWaveform(timings, amplitudes, -1))
    }

    // A purr: 25 beats a second that swell with the breath, as in Feel.swift.
    fun startPurr() {
        if (purring || !allowed() || vibrator?.hasAmplitudeControl() != true) return
        purring = true
        val beats = 75
        val timings = LongArray(beats * 2 + 1)
        val amplitudes = IntArray(beats * 2 + 1)
        for (i in 0 until beats) {
            val breath = abs(sin(i / beats.toDouble() * 2 * PI)).toFloat()
            timings[i * 2 + 1] = 20
            timings[i * 2 + 2] = 20
            amplitudes[i * 2 + 1] = amplitude(((0.16f + 0.12f * breath) * 255).toInt())
        }
        vibrator?.vibrate(VibrationEffect.createWaveform(timings, amplitudes, 1))
    }

    fun stopPurr() {
        if (!purring) return
        purring = false
        vibrator?.cancel()
    }

    fun cancel() {
        purring = false
        vibrator?.cancel()
    }

    private fun amplitude(wanted: Int): Int =
        if (vibrator?.hasAmplitudeControl() == true) wanted.coerceIn(1, 255)
        else VibrationEffect.DEFAULT_AMPLITUDE

    private fun effect(length: Long, wanted: Int): VibrationEffect =
        if (vibrator?.hasAmplitudeControl() == true) {
            VibrationEffect.createOneShot(length, wanted.coerceIn(1, 255))
        } else {
            VibrationEffect.createOneShot(minOf(length, 30L), VibrationEffect.DEFAULT_AMPLITUDE)
        }

    companion object {
        /**
         * A tap of Feel.swift as a length in milliseconds and an amplitude
         * 1..255: stronger is longer and harder, sharper is shorter.
         */
        fun beat(strength: Float, sharp: Float): Pair<Long, Int> {
            val s = strength.coerceIn(0f, 1f)
            val length = (16 + 52 * s * (1.15f - sharp.coerceIn(0f, 1f))).roundToLong()
            val amplitude = (45 + 210 * s).toInt()
            return length to amplitude
        }
    }
}
