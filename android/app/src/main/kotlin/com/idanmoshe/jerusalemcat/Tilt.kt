package com.idanmoshe.jerusalemcat

import android.content.Context
import android.hardware.Sensor
import android.hardware.SensorEvent
import android.hardware.SensorEventListener
import android.hardware.SensorManager
import android.os.Build
import android.view.Surface
import android.view.WindowManager
import com.jerusalemcat.play.Lean

/**
 * The phone's own feeling of how it is held, for Lean (plan step 4.5).
 * The Redmi 15C has no gyroscope, so this is the gravity sensor where there
 * is one - the system has already eased it - and the accelerometer alone
 * where there is not, eased more in Lean. Never the gyroscope, even on a
 * phone that has one: the easing is tuned for what the weakest phone gives,
 * and one behaviour is easier to trust than two.
 */
class Tilt(private val context: Context) : SensorEventListener {
    private val sensors = context.getSystemService(Context.SENSOR_SERVICE) as SensorManager
    private val windows = context.getSystemService(Context.WINDOW_SERVICE) as WindowManager
    private val gravity = sensors.getDefaultSensor(Sensor.TYPE_GRAVITY)
    private val sensor = gravity ?: sensors.getDefaultSensor(Sensor.TYPE_ACCELEROMETER)
    private val lean = Lean(tau = if (gravity != null) 0.04 else 0.12)

    var isOn = false
        private set
    val isThere: Boolean get() = sensor != null

    private var last = 0L // nanoseconds of the last reading

    /** The way the phone is held now is straight ahead. */
    fun start() {
        lean.start()
        last = 0L
        if (isOn || sensor == null) return
        // About fifty readings a second: as fast as the pictures, no faster.
        isOn = sensors.registerListener(this, sensor, SensorManager.SENSOR_DELAY_GAME)
    }

    fun stop() {
        if (!isOn) return
        sensors.unregisterListener(this)
        isOn = false
    }

    /** Once a picture: how far to a side the phone leans, -1 to 1, or null if there is no sensor. */
    fun aside(): Float? = if (sensor == null) null else lean.aside

    override fun onSensorChanged(event: SensorEvent) {
        val dt = if (last == 0L) 0.0 else (event.timestamp - last) / 1e9
        last = event.timestamp
        lean.feel(
            event.values[0].toDouble(),
            event.values[1].toDouble(),
            event.values[2].toDouble(),
            dt,
            event.timestamp / 1e9,
            hold(),
        )
    }

    override fun onAccuracyChanged(sensor: Sensor?, accuracy: Int) = Unit

    /**
     * Where the phone's top is. The rotation is the picture's, against the
     * phone's natural way up, which on a phone is upright: turned counter-
     * clockwise the top points left, and the picture is drawn turned back.
     * To be checked on the 15C in landscape, where a mistake here would steer
     * the wrong way; upright it cannot be wrong.
     */
    @Suppress("DEPRECATION")
    private fun hold(): Lean.Hold {
        val rotation = if (Build.VERSION.SDK_INT >= 30) context.display?.rotation
        else windows.defaultDisplay?.rotation
        return when (rotation) {
            Surface.ROTATION_90 -> Lean.Hold.topLeft
            Surface.ROTATION_180 -> Lean.Hold.upsideDown
            Surface.ROTATION_270 -> Lean.Hold.topRight
            else -> Lean.Hold.upright
        }
    }
}
