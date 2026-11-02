package com.example.silencesync

import android.content.Context
import android.content.SharedPreferences
import android.hardware.Sensor
import android.hardware.SensorEvent
import android.hardware.SensorEventListener
import android.hardware.SensorManager
import android.media.AudioManager
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager
import android.util.Log
import kotlin.math.abs

class FlipToSilenceManager private constructor() : SensorEventListener {
    companion object {
        private const val TAG = "FlipToSilence"
        const val PREFS_FLIP_ENABLED = "flutter.silencesync_flip_to_silence_enabled"
        const val PREFS_FLIP_MODE = "flutter.silencesync_flip_silence_mode"
        const val PREFS_FLIP_VIBRATE = "flutter.silencesync_flip_vibrate_feedback"
        const val PREFS_PRE_FLIP_MODE = "silencesync_pre_flip_ringer_mode"

        @Volatile
        private var instance: FlipToSilenceManager? = null

        fun getInstance(): FlipToSilenceManager {
            return instance ?: synchronized(this) {
                instance ?: FlipToSilenceManager().also { instance = it }
            }
        }
    }

    private var context: Context? = null
    private var sensorManager: SensorManager? = null
    private var accelerometer: Sensor? = null
    private var proximitySensor: Sensor? = null

    private var isListening = false
    private var isFaceDown = false
    private var isProximityCovered = false
    private var isCurrentlyFlipped = false

    private val handler = Handler(Looper.getMainLooper())
    private var flipDownRunnable: Runnable? = null
    private var flipUpRunnable: Runnable? = null

    fun startListening(ctx: Context) {
        val appCtx = ctx.applicationContext
        this.context = appCtx

        val prefs = appCtx.getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
        val isEnabled = prefs.getBoolean(PREFS_FLIP_ENABLED, true)
        if (!isEnabled) {
            Log.d(TAG, "Flip to silence is disabled by user.")
            stopListening()
            return
        }

        if (isListening) return

        sensorManager = appCtx.getSystemService(Context.SENSOR_SERVICE) as? SensorManager
        accelerometer = sensorManager?.getDefaultSensor(Sensor.TYPE_ACCELEROMETER)
        proximitySensor = sensorManager?.getDefaultSensor(Sensor.TYPE_PROXIMITY)

        if (accelerometer != null) {
            sensorManager?.registerListener(this, accelerometer, SensorManager.SENSOR_DELAY_NORMAL)
        }
        if (proximitySensor != null) {
            sensorManager?.registerListener(this, proximitySensor, SensorManager.SENSOR_DELAY_NORMAL)
        }

        isListening = true
        Log.d(TAG, "FlipToSilenceManager sensor listening started.")
    }

    fun stopListening() {
        if (!isListening) return
        sensorManager?.unregisterListener(this)
        isListening = false
        flipDownRunnable?.let { handler.removeCallbacks(it) }
        flipUpRunnable?.let { handler.removeCallbacks(it) }
        Log.d(TAG, "FlipToSilenceManager sensor listening stopped.")
    }

    override fun onSensorChanged(event: SensorEvent?) {
        if (event == null) return

        when (event.sensor.type) {
            Sensor.TYPE_ACCELEROMETER -> {
                val x = event.values[0]
                val y = event.values[1]
                val z = event.values[2]

                // When phone is placed flat face-down on a table:
                // Earth gravity (approx -9.8 m/s²) is entirely on the negative Z axis.
                // X and Y are nearly zero (< 3.5 m/s²).
                val flatFaceDown = z < -6.5f && abs(x) < 3.8f && abs(y) < 3.8f
                if (flatFaceDown != isFaceDown) {
                    isFaceDown = flatFaceDown
                    evaluateFlipState()
                }
            }

            Sensor.TYPE_PROXIMITY -> {
                val distance = event.values[0]
                val maxRange = proximitySensor?.maximumRange ?: 5.0f
                // Proximity is covered when resting against table surface (0 or near 0)
                val covered = distance < (maxRange.coerceAtMost(2.0f))
                if (covered != isProximityCovered) {
                    isProximityCovered = covered
                    evaluateFlipState()
                }
            }
        }
    }

    override fun onAccuracyChanged(sensor: Sensor?, accuracy: Int) {}

    private fun evaluateFlipState() {
        val targetFlipped = isFaceDown && isProximityCovered

        if (targetFlipped && !isCurrentlyFlipped) {
            // Cancel any pending flip-up
            flipUpRunnable?.let { handler.removeCallbacks(it) }

            // Debounce for 350ms so accidental motions in mid-air don't trigger silence
            flipDownRunnable?.let { handler.removeCallbacks(it) }
            val runnable = Runnable {
                if (isFaceDown && isProximityCovered && !isCurrentlyFlipped) {
                    triggerFlipToSilence()
                }
            }
            flipDownRunnable = runnable
            handler.postDelayed(runnable, 350)
        } else if (!targetFlipped && isCurrentlyFlipped) {
            // Cancel any pending flip-down
            flipDownRunnable?.let { handler.removeCallbacks(it) }

            // Debounce for 350ms for stable pickup detection
            flipUpRunnable?.let { handler.removeCallbacks(it) }
            val runnable = Runnable {
                if (!isFaceDown || !isProximityCovered) {
                    restoreFromFlipToSilence()
                }
            }
            flipUpRunnable = runnable
            handler.postDelayed(runnable, 350)
        }
    }

    private fun triggerFlipToSilence() {
        val ctx = context ?: return
        isCurrentlyFlipped = true
        Log.i(TAG, "⚡ Device placed face-down on table! Activating Flip to Silence.")

        val prefs = ctx.getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
        val modeStr = prefs.getString(PREFS_FLIP_MODE, "silent")?.lowercase() ?: "silent"
        val vibrateFeedback = prefs.getBoolean(PREFS_FLIP_VIBRATE, true)

        // Save current ringer mode before silencing so we can restore it on pickup
        val am = ctx.getSystemService(Context.AUDIO_SERVICE) as? AudioManager
        val currentMode = am?.ringerMode ?: AudioManager.RINGER_MODE_NORMAL
        prefs.edit().putInt(PREFS_PRE_FLIP_MODE, currentMode).apply()

        // Set device ringer to Silent or Vibrate
        val targetMode = if (modeStr == "vibrate") "VIBRATE" else "SILENT"
        SoundManager.setImmediateRingerMode(ctx, targetMode)

        // Provide tactile confirmation vibration (80ms)
        if (vibrateFeedback) {
            vibrateDevice(ctx, 80)
        }

        // Notify Flutter UI
        SoundSchedulerPlugin.notifyFlipState(true)

        // Update foreground service notification
        SilenceSyncForegroundService.updateNotification(ctx)
    }

    private fun restoreFromFlipToSilence() {
        val ctx = context ?: return
        isCurrentlyFlipped = false
        Log.i(TAG, "⚡ Device picked up / flipped face-up. Restoring sound state.")

        val prefs = ctx.getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
        val vibrateFeedback = prefs.getBoolean(PREFS_FLIP_VIBRATE, true)

        // Restore sound mode via schedule synchronization or previous mode
        AlarmHelper.checkAndApplyCurrentSchedule(ctx)

        // Provide subtle pickup feedback (35ms)
        if (vibrateFeedback) {
            vibrateDevice(ctx, 35)
        }

        // Notify Flutter UI
        SoundSchedulerPlugin.notifyFlipState(false)

        // Update foreground service notification
        SilenceSyncForegroundService.updateNotification(ctx)
    }

    private fun vibrateDevice(ctx: Context, durationMs: Long) {
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                val vibratorManager = ctx.getSystemService(Context.VIBRATOR_MANAGER_SERVICE) as? VibratorManager
                vibratorManager?.defaultVibrator?.vibrate(
                    VibrationEffect.createOneShot(durationMs, VibrationEffect.DEFAULT_AMPLITUDE)
                )
            } else {
                @Suppress("DEPRECATION")
                val vibrator = ctx.getSystemService(Context.VIBRATOR_SERVICE) as? Vibrator
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                    vibrator?.vibrate(VibrationEffect.createOneShot(durationMs, VibrationEffect.DEFAULT_AMPLITUDE))
                } else {
                    @Suppress("DEPRECATION")
                    vibrator?.vibrate(durationMs)
                }
            }
        } catch (e: Exception) {
            Log.e(TAG, "Vibration failed: ${e.message}")
        }
    }
}

