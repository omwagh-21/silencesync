package com.example.silencesync

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.ServiceInfo
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.util.Log
import androidx.core.app.NotificationCompat
import androidx.core.content.ContextCompat
import org.json.JSONArray

class SilenceSyncForegroundService : Service() {
    companion object {
        private const val TAG = "ForegroundService"
        const val CHANNEL_ID = "silencesync_foreground_service"
        const val NOTIFICATION_ID = 9931

        const val ACTION_START = "com.example.silencesync.ACTION_START_SERVICE"
        const val ACTION_STOP = "com.example.silencesync.ACTION_STOP_SERVICE"
        const val ACTION_UPDATE_NOTIFICATION = "com.example.silencesync.ACTION_UPDATE_NOTIFICATION"

        private val mainHandler = Handler(Looper.getMainLooper())

        @Volatile
        private var activeInstance: SilenceSyncForegroundService? = null

        @Volatile
        var isRunning: Boolean = false
            private set

        fun startService(context: Context) {
            val intent = Intent(context, SilenceSyncForegroundService::class.java).apply {
                action = ACTION_START
            }
            try {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                    ContextCompat.startForegroundService(context, intent)
                } else {
                    context.startService(intent)
                }
            } catch (e: Exception) {
                Log.e(TAG, "Failed to start foreground service: ${e.message}", e)
            }
        }

        fun stopService(context: Context) {
            val intent = Intent(context, SilenceSyncForegroundService::class.java).apply {
                action = ACTION_STOP
            }
            try {
                context.startService(intent)
            } catch (e: Exception) {
                Log.e(TAG, "Failed to stop foreground service: ${e.message}", e)
            }
        }

        fun updateNotification(context: Context) {
            if (!isRunning) return
            val instance = activeInstance ?: return
            mainHandler.post {
                if (activeInstance === instance && isRunning) {
                    instance.updateForegroundNotification()
                }
            }
        }
    }

    private var timeTickReceiver: BroadcastReceiver? = null
    private var lastNotificationKey: String? = null

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onCreate() {
        super.onCreate()
        Log.d(TAG, "SilenceSyncForegroundService onCreate")
        activeInstance = this
        isRunning = true
        createNotificationChannel()
        startAsForeground()
        registerTimeTickReceiver()
        FlipToSilenceManager.getInstance().startListening(applicationContext)
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        val action = intent?.action ?: ACTION_START
        Log.d(TAG, "onStartCommand action: $action")

        if (action == ACTION_STOP) {
            isRunning = false
            activeInstance = null
            lastNotificationKey = null
            stopForeground(STOP_FOREGROUND_REMOVE)
            stopSelf()
            return START_NOT_STICKY
        }

        activeInstance = this
        isRunning = true

        // Only refresh the notification for update actions; never re-enter schedule checks.
        if (action == ACTION_UPDATE_NOTIFICATION) {
            updateForegroundNotification()
            return START_STICKY
        }

        // Ensure current schedule is synchronized with ringer
        AlarmHelper.checkAndApplyCurrentSchedule(applicationContext)
        updateForegroundNotification()

        return START_STICKY
    }

    private fun registerTimeTickReceiver() {
        if (timeTickReceiver != null) return

        timeTickReceiver = object : BroadcastReceiver() {
            override fun onReceive(context: Context?, intent: Intent?) {
                if (context == null) return
                // Check if any schedule needs to activate or restore sound
                AlarmHelper.checkAndApplyCurrentSchedule(context)
                updateForegroundNotification()
            }
        }

        val filter = IntentFilter().apply {
            addAction(Intent.ACTION_TIME_TICK)
            addAction(Intent.ACTION_TIME_CHANGED)
            addAction(Intent.ACTION_TIMEZONE_CHANGED)
            addAction(Intent.ACTION_SCREEN_ON)
        }
        registerReceiver(timeTickReceiver, filter)
        Log.d(TAG, "Time tick and screen listener registered for background monitoring")
    }

    private fun unregisterTimeTickReceiver() {
        timeTickReceiver?.let {
            try {
                unregisterReceiver(it)
            } catch (e: Exception) {
                Log.w(TAG, "Error unregistering receiver: ${e.message}")
            }
            timeTickReceiver = null
        }
    }

    private fun createNotificationChannel() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val name = "SilenceSync Background Monitor"
            val descriptionText = "Keeps SilenceSync running in background to automate sound profiles reliably."
            val importance = NotificationManager.IMPORTANCE_LOW
            val channel = NotificationChannel(CHANNEL_ID, name, importance).apply {
                description = descriptionText
                setShowBadge(false)
                setSound(null, null)
                enableVibration(false)
            }
            val notificationManager = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            notificationManager.createNotificationChannel(channel)
        }
    }

    private fun startAsForeground() {
        val (key, notification) = buildServiceNotificationWithKey()
        lastNotificationKey = key
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
            startForeground(NOTIFICATION_ID, notification, ServiceInfo.FOREGROUND_SERVICE_TYPE_SPECIAL_USE)
        } else {
            startForeground(NOTIFICATION_ID, notification)
        }
    }

    fun updateForegroundNotification() {
        try {
            val (key, notification) = buildServiceNotificationWithKey()
            if (key == lastNotificationKey) return
            lastNotificationKey = key
            val notificationManager = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            notificationManager.notify(NOTIFICATION_ID, notification)
        } catch (e: Exception) {
            Log.e(TAG, "Failed to update notification: ${e.message}")
        }
    }

    private fun buildServiceNotificationWithKey(): Pair<String, Notification> {
        val prefs = getSharedPreferences(AlarmHelper.PREFS_NAME, Context.MODE_PRIVATE)
        val activeId = prefs.getString(AlarmHelper.KEY_ACTIVE_SCHEDULE_ID, null)
        val activeTitle = prefs.getString(AlarmHelper.KEY_ACTIVE_SCHEDULE_TITLE, null)
        val schedulesJson = prefs.getString(AlarmHelper.KEY_SCHEDULES, "[]") ?: "[]"

        var enabledCount = 0
        try {
            val arr = JSONArray(schedulesJson)
            for (i in 0 until arr.length()) {
                if (arr.getJSONObject(i).optBoolean("isEnabled", true)) {
                    enabledCount++
                }
            }
        } catch (_: Exception) {}

        val ringerMode = SoundManager.getCurrentRingerMode(this)
        val key = "$activeId|$activeTitle|$enabledCount|$ringerMode"

        // Launch app on notification tap
        val launchIntent = packageManager.getLaunchIntentForPackage(packageName)
        val contentPendingIntent = PendingIntent.getActivity(
            this,
            0,
            launchIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        val builder = NotificationCompat.Builder(this, CHANNEL_ID)
            .setOngoing(true)
            .setSmallIcon(android.R.drawable.ic_lock_silent_mode)
            .setContentIntent(contentPendingIntent)
            .setPriority(NotificationCompat.PRIORITY_LOW)
            .setCategory(NotificationCompat.CATEGORY_SERVICE)

        if (activeId != null) {
            builder.setContentTitle("SilenceSync: ${activeTitle ?: "Routine"} Active")
                .setContentText("Phone mode: $ringerMode · Tap to manage or restore sound")

            // Quick Restore Sound button right in notification
            val restoreIntent = Intent(this, ScheduleAlarmReceiver::class.java).apply {
                action = AlarmHelper.ACTION_RESTORE_SOUND
            }
            val restorePendingIntent = PendingIntent.getBroadcast(
                this,
                2,
                restoreIntent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
            builder.addAction(
                android.R.drawable.ic_lock_silent_mode_off,
                "Restore Sound",
                restorePendingIntent
            )
        } else {
            builder.setContentTitle("SilenceSync Background Monitor Active")
                .setContentText("Monitoring $enabledCount routine(s) in background · Phone in $ringerMode mode")
        }

        return Pair(key, builder.build())
    }

    override fun onDestroy() {
        super.onDestroy()
        Log.d(TAG, "SilenceSyncForegroundService onDestroy")
        isRunning = false
        if (activeInstance === this) {
            activeInstance = null
        }
        lastNotificationKey = null
        FlipToSilenceManager.getInstance().stopListening()
        unregisterTimeTickReceiver()
    }
}
