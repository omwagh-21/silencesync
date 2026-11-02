package com.example.silencesync

import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.media.AudioManager
import android.os.Build
import android.util.Log
import androidx.core.app.NotificationCompat

object SoundManager {
    private const val TAG = "SoundManager"
    const val CHANNEL_ID = "silencesync_active_channel"
    private const val NOTIFICATION_ID = 8821

    fun hasDndAccess(context: Context): Boolean {
        val notificationManager = context.getSystemService(Context.NOTIFICATION_SERVICE) as? NotificationManager
            ?: return false
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            notificationManager.isNotificationPolicyAccessGranted
        } else {
            true
        }
    }

    fun applySilence(
        context: Context,
        scheduleId: String,
        scheduleTitle: String,
        silenceMode: String
    ): Boolean {
        val audioManager = context.getSystemService(Context.AUDIO_SERVICE) as? AudioManager ?: return false
        val notificationManager = context.getSystemService(Context.NOTIFICATION_SERVICE) as? NotificationManager ?: return false

        val prefs = context.getSharedPreferences(AlarmHelper.PREFS_NAME, Context.MODE_PRIVATE)

        // If no schedule was previously active, save current ringer mode
        val currentlyActive = prefs.getString(AlarmHelper.KEY_ACTIVE_SCHEDULE_ID, null)
        if (currentlyActive == null) {
            val currentMode = audioManager.ringerMode
            prefs.edit().putInt(AlarmHelper.KEY_PREVIOUS_RINGER_MODE, currentMode).apply()
            Log.d(TAG, "Saved previous ringer mode: $currentMode")
        }

        prefs.edit()
            .putString(AlarmHelper.KEY_ACTIVE_SCHEDULE_ID, scheduleId)
            .putString(AlarmHelper.KEY_ACTIVE_SCHEDULE_TITLE, scheduleTitle)
            .apply()

        val hasAccess = hasDndAccess(context)
        Log.d(TAG, "Applying mode: $silenceMode for '$scheduleTitle'. DND access: $hasAccess")

        try {
            when (silenceMode.uppercase()) {
                "VIBRATE" -> {
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M && hasAccess) {
                        notificationManager.setInterruptionFilter(NotificationManager.INTERRUPTION_FILTER_ALL)
                    }
                    audioManager.ringerMode = AudioManager.RINGER_MODE_VIBRATE
                }
                "DND" -> {
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M && hasAccess) {
                        notificationManager.setInterruptionFilter(NotificationManager.INTERRUPTION_FILTER_PRIORITY)
                    }
                    audioManager.ringerMode = AudioManager.RINGER_MODE_SILENT
                }
                "SILENT" -> {
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M && hasAccess) {
                        notificationManager.setInterruptionFilter(NotificationManager.INTERRUPTION_FILTER_NONE)
                    }
                    audioManager.ringerMode = AudioManager.RINGER_MODE_SILENT
                }
                else -> {
                    audioManager.ringerMode = AudioManager.RINGER_MODE_SILENT
                }
            }
        } catch (e: Exception) {
            Log.e(TAG, "Failed to set ringer mode: ${e.message}", e)
            return false
        }

        if (SilenceSyncForegroundService.isRunning) {
            SilenceSyncForegroundService.updateNotification(context)
        } else {
            showActiveNotification(context, scheduleTitle, silenceMode)
        }
        return true
    }

    fun restoreSound(context: Context): Boolean {
        val audioManager = context.getSystemService(Context.AUDIO_SERVICE) as? AudioManager ?: return false
        val notificationManager = context.getSystemService(Context.NOTIFICATION_SERVICE) as? NotificationManager ?: return false
        val prefs = context.getSharedPreferences(AlarmHelper.PREFS_NAME, Context.MODE_PRIVATE)

        val previousMode = prefs.getInt(AlarmHelper.KEY_PREVIOUS_RINGER_MODE, AudioManager.RINGER_MODE_NORMAL)
        Log.d(TAG, "Restoring sound to previous mode: $previousMode")

        prefs.edit()
            .remove(AlarmHelper.KEY_ACTIVE_SCHEDULE_ID)
            .remove(AlarmHelper.KEY_ACTIVE_SCHEDULE_TITLE)
            .apply()

        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M && hasDndAccess(context)) {
                notificationManager.setInterruptionFilter(NotificationManager.INTERRUPTION_FILTER_ALL)
            }
            audioManager.ringerMode = previousMode
        } catch (e: Exception) {
            Log.e(TAG, "Failed to restore sound: ${e.message}", e)
            return false
        }

        dismissActiveNotification(context)
        SilenceSyncForegroundService.updateNotification(context)
        checkAndShowMissedCallsAlert(context)
        return true
    }

    private fun ensureNotificationChannel(context: Context) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val name = "SilentSync Schedule"
            val descriptionText = "Displays active silence schedule state with quick restore"
            val importance = NotificationManager.IMPORTANCE_LOW
            val channel = NotificationChannel(CHANNEL_ID, name, importance).apply {
                description = descriptionText
                setShowBadge(false)
            }
            val notificationManager = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            notificationManager.createNotificationChannel(channel)
        }
    }

    private fun showActiveNotification(context: Context, routineTitle: String, mode: String) {
        ensureNotificationChannel(context)

        // Launch app on tap
        val launchIntent = context.packageManager.getLaunchIntentForPackage(context.packageName)
        val contentPendingIntent = PendingIntent.getActivity(
            context,
            0,
            launchIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        // Action: Restore Sound Now
        val restoreIntent = Intent(context, ScheduleAlarmReceiver::class.java).apply {
            action = AlarmHelper.ACTION_RESTORE_SOUND
        }
        val restorePendingIntent = PendingIntent.getBroadcast(
            context,
            1,
            restoreIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        val modeLabel = when (mode.uppercase()) {
            "VIBRATE" -> "Vibrate"
            "DND" -> "Do Not Disturb"
            else -> "Silent"
        }

        val notification = NotificationCompat.Builder(context, CHANNEL_ID)
            .setSmallIcon(android.R.drawable.ic_lock_silent_mode)
            .setContentTitle("SilentSync: $routineTitle Active")
            .setContentText("Phone set to $modeLabel mode by schedule.")
            .setOngoing(true)
            .setContentIntent(contentPendingIntent)
            .addAction(
                android.R.drawable.ic_lock_silent_mode_off,
                "Restore Sound",
                restorePendingIntent
            )
            .setPriority(NotificationCompat.PRIORITY_LOW)
            .build()

        val notificationManager = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        notificationManager.notify(NOTIFICATION_ID, notification)
    }

    fun dismissActiveNotification(context: Context) {
        val notificationManager = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        notificationManager.cancel(NOTIFICATION_ID)
    }

    fun getCurrentRingerMode(context: Context): String {
        val audioManager = context.getSystemService(Context.AUDIO_SERVICE) as? AudioManager ?: return "NORMAL"
        return when (audioManager.ringerMode) {
            AudioManager.RINGER_MODE_SILENT -> "SILENT"
            AudioManager.RINGER_MODE_VIBRATE -> "VIBRATE"
            AudioManager.RINGER_MODE_NORMAL -> "NORMAL"
            else -> "NORMAL"
        }
    }

    fun setImmediateRingerMode(context: Context, mode: String): Boolean {
        val audioManager = context.getSystemService(Context.AUDIO_SERVICE) as? AudioManager ?: return false
        val notificationManager = context.getSystemService(Context.NOTIFICATION_SERVICE) as? NotificationManager ?: return false
        val hasAccess = hasDndAccess(context)

        try {
            when (mode.uppercase()) {
                "SILENT" -> {
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M && hasAccess) {
                        notificationManager.setInterruptionFilter(NotificationManager.INTERRUPTION_FILTER_NONE)
                    }
                    audioManager.ringerMode = AudioManager.RINGER_MODE_SILENT
                }
                "VIBRATE" -> {
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M && hasAccess) {
                        notificationManager.setInterruptionFilter(NotificationManager.INTERRUPTION_FILTER_ALL)
                    }
                    audioManager.ringerMode = AudioManager.RINGER_MODE_VIBRATE
                }
                "DND" -> {
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M && hasAccess) {
                        notificationManager.setInterruptionFilter(NotificationManager.INTERRUPTION_FILTER_PRIORITY)
                    }
                    audioManager.ringerMode = AudioManager.RINGER_MODE_SILENT
                }
                "NORMAL" -> {
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M && hasAccess) {
                        notificationManager.setInterruptionFilter(NotificationManager.INTERRUPTION_FILTER_ALL)
                    }
                    audioManager.ringerMode = AudioManager.RINGER_MODE_NORMAL
                }
            }
            return true
        } catch (e: Exception) {
            Log.e(TAG, "Error setting immediate mode: ${e.message}", e)
            return false
        }
    }

    private fun checkAndShowMissedCallsAlert(context: Context) {
        val prefs = context.getSharedPreferences(AlarmHelper.PREFS_NAME, Context.MODE_PRIVATE)
        val alertsEnabled = prefs.getBoolean("flutter.silencesync_missed_alerts_enabled", true)
        if (!alertsEnabled) return

        val missedJson = prefs.getString("flutter.silencesync_missed_silent_calls", null) ?: return
        try {
            val array = org.json.JSONArray(missedJson)
            if (array.length() > 0) {
                val count = array.length()
                val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as? NotificationManager ?: return

                val channelId = "silencesync_missed_alerts_channel"
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                    val channel = NotificationChannel(
                        channelId,
                        "Missed Calls During Silence",
                        NotificationManager.IMPORTANCE_DEFAULT
                    ).apply {
                        description = "Alerts about missed phone calls after quiet time ends"
                    }
                    nm.createNotificationChannel(channel)
                }

                val launchIntent = context.packageManager.getLaunchIntentForPackage(context.packageName)
                val contentPendingIntent = PendingIntent.getActivity(
                    context,
                    0,
                    launchIntent,
                    PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
                )

                val notif = NotificationCompat.Builder(context, channelId)
                    .setSmallIcon(R.mipmap.ic_launcher)
                    .setContentTitle("Missed Calls During Quiet Mode")
                    .setContentText("You had $count missed call${if (count > 1) "s" else ""} during your silent routine.")
                    .setAutoCancel(true)
                    .setContentIntent(contentPendingIntent)
                    .setPriority(NotificationCompat.PRIORITY_DEFAULT)
                    .build()

                nm.notify(9922, notif)
            }
        } catch (e: Exception) {
            Log.e(TAG, "Error checking missed calls alert: ${e.message}")
        }
    }
}
