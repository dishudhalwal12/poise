package app.tauri.poise

import android.content.Context
import android.hardware.Sensor
import android.hardware.SensorEvent
import android.hardware.SensorEventListener
import android.hardware.SensorManager
import kotlin.math.abs
import kotlin.math.atan2
import kotlin.math.PI

/**
 * Throttled (100ms) Android accelerometer tilt-level monitor.
 * Reports lateral roll angle in degrees and whether the phone is level (±3°).
 */
class TiltMonitor(
    context: Context,
    private val throttleMs: Long = 100L,
    private val levelToleranceDeg: Double = 3.0,
    private val onTiltChanged: (tiltDegrees: Double, isLevel: Boolean) -> Unit,
) : SensorEventListener {

    private val sensorManager = context.getSystemService(Context.SENSOR_SERVICE) as? SensorManager
    private val accelerometer = sensorManager?.getDefaultSensor(Sensor.TYPE_ACCELEROMETER)
    private var lastEmitMs = 0L

    val isAvailable: Boolean
        get() = accelerometer != null

    fun start() {
        val sensor = accelerometer ?: return
        sensorManager?.registerListener(this, sensor, SensorManager.SENSOR_DELAY_UI)
    }

    fun stop() {
        sensorManager?.unregisterListener(this)
    }

    override fun onSensorChanged(event: SensorEvent?) {
        val values = event?.values ?: return
        if (values.size < 2) return

        val now = System.currentTimeMillis()
        if (now - lastEmitMs < throttleMs) return
        lastEmitMs = now

        val rollDeg = atan2(values[0].toDouble(), values[1].toDouble()) * (180.0 / PI)
        if (!rollDeg.isFinite()) return

        onTiltChanged(rollDeg, abs(rollDeg) <= levelToleranceDeg)
    }

    override fun onAccuracyChanged(sensor: Sensor?, accuracy: Int) {
        // Not required for horizon roll calculation.
    }
}
