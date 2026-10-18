package com.example.silencesync

import android.app.NotificationChannel
import android.app.NotificationManager
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.media.AudioManager
import android.os.Build
import android.telephony.TelephonyManager
import android.util.Log
import androidx.core.app.NotificationCompat
import org.json.JSONArray
import org.json.JSONObject

class PhoneStateReceiver : BroadcastReceiver() {
    companion object {
        private const val TAG = "PhoneStateReceiver"
        private const val EMERGENCY_CHANNEL_ID = "silencesync_emergency_call_channel"
        private const val EMERGENCY_NOTIF_ID = 9911
        private const val PREFS_NAME = "FlutterSharedPreferences"

        // Tracks state across calls in memory
        private var isEmergencyOverriding = false
        private var savedRingerMode = AudioManager.RINGER_MODE_NORMAL
        private var lastCallNumber: String? = null
        private var lastCallTime: Long = 0L
        private var callCountInWindow = 0
    }

    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action != TelephonyManager.ACTION_PHONE_STATE_CHANGED) return

        val stateStr = intent.getStringExtra(TelephonyManager.EXTRA_STATE) ?: return
        val incomingNumber = intent.getStringExtra(TelephonyManager.EXTRA_INCOMING_NUMBER) ?: ""

        Log.d(TAG, "Phone state changed: $stateStr, incoming: $incomingNumber")

        val audioManager = context.getSystemService(Context.AUDIO_SERVICE) as? AudioManager ?: return
        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)

        when (stateStr) {
            TelephonyManager.EXTRA_STATE_RINGING -> {
                handleIncomingRinging(context, audioManager, prefs, incomingNumber)
            }
            TelephonyManager.EXTRA_STATE_IDLE -> {
                handleCallEnded(context, audioManager)
            }
            TelephonyManager.EXTRA_STATE_OFFHOOK -> {
                // Call answered - maintain sound behavior during call
            }
        }
    }

    private fun handleIncomingRinging(
        context: Context,
        audioManager: AudioManager,
        prefs: android.content.SharedPreferences,
        incomingNumber: String
    ) {
        val now = System.currentTimeMillis()
        val repeatEnabled = prefs.getBoolean("flutter.silencesync_repeat_calls_enabled", true)
        val repeatWindowMins = (prefs.getLong("flutter.silencesync_repeat_window_minutes", 5L)).toInt()
        val requiredCount = (prefs.getLong("flutter.silencesync_repeat_required_count", 2L)).toInt()
        val vipBypassEnabled = prefs.getBoolean("flutter.silencesync_vip_bypass_enabled", true)
        val vipJson = prefs.getString("flutter.silencesync_vip_contacts", null)

        val cleanIncoming = incomingNumber.replace(Regex("[^0-9]"), "")

        // 1. Check VIP Match
        var matchedVipName: String? = null
        if (vipBypassEnabled && !vipJson.isNullOrEmpty() && cleanIncoming.isNotEmpty()) {
            try {
                val array = JSONArray(vipJson)
                for (i in 0 until array.length()) {
                    val obj = array.getJSONObject(i)
                    val isEnabled = obj.optBoolean("isEnabled", true)
                    if (!isEnabled) continue

                    val vipPhone = obj.optString("phoneNumber", "").replace(Regex("[^0-9]"), "")
                    if (vipPhone.isNotEmpty()) {
                        if (cleanIncoming == vipPhone ||
                            (cleanIncoming.length >= 7 && vipPhone.endsWith(cleanIncoming)) ||
                            (vipPhone.length >= 7 && cleanIncoming.endsWith(vipPhone))
                        ) {
                            matchedVipName = obj.optString("name", "VIP Contact")
                            break
                        }
                    }
                }
            } catch (e: Exception) {
                Log.e(TAG, "Error parsing VIP contacts: ${e.message}")
            }
        }

        // 2. Check Repeat Caller Threshold
        var isRepeatThresholdMet = false
        if (cleanIncoming.isNotEmpty()) {
            val windowMillis = repeatWindowMins * 60 * 1000L
            if (lastCallNumber == cleanIncoming && (now - lastCallTime) <= windowMillis) {
                callCountInWindow++
            } else {
                lastCallNumber = cleanIncoming
                callCountInWindow = 1
            }
            lastCallTime = now

            if (repeatEnabled && callCountInWindow >= requiredCount) {
                isRepeatThresholdMet = true
            }
        }

        // 3. Trigger Emergency Sound Override if VIP or Repeat Threshold
        if (matchedVipName != null || isRepeatThresholdMet) {
            val reason = if (matchedVipName != null) {
                "VIP Contact ($matchedVipName)"
            } else {
                "Repeat Caller ($callCountInWindow calls in $repeatWindowMins min)"
            }

            Log.i(TAG, "Triggering emergency ringer override: $reason")

            if (!isEmergencyOverriding) {
                savedRingerMode = audioManager.ringerMode
                isEmergencyOverriding = true
            }

            try {
                // If DND is active, temporarily relax notification policy
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M && SoundManager.hasDndAccess(context)) {
                    val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as? NotificationManager
                    nm?.setInterruptionFilter(NotificationManager.INTERRUPTION_FILTER_ALL)
                }

                // Restore ringer to Normal and max volume
                audioManager.ringerMode = AudioManager.RINGER_MODE_NORMAL
                val maxVol = audioManager.getStreamMaxVolume(AudioManager.STREAM_RING)
                audioManager.setStreamVolume(AudioManager.STREAM_RING, maxVol, 0)

                showEmergencyNotification(context, reason, incomingNumber)
            } catch (e: Exception) {
                Log.e(TAG, "Failed to apply emergency ringer override: ${e.message}")
            }
        }
    }

    private fun handleCallEnded(context: Context, audioManager: AudioManager) {
        if (isEmergencyOverriding) {
            Log.i(TAG, "Call ended. Restoring pre-override ringer mode: $savedRingerMode")
            isEmergencyOverriding = false

            try {
                val prefs = context.getSharedPreferences(AlarmHelper.PREFS_NAME, Context.MODE_PRIVATE)
                val activeSchedId = prefs.getString(AlarmHelper.KEY_ACTIVE_SCHEDULE_ID, null)
                val activeSchedTitle = prefs.getString(AlarmHelper.KEY_ACTIVE_SCHEDULE_TITLE, "Routine") ?: "Routine"

                if (activeSchedId != null) {
                    // Re-apply active silence routine
                    SoundManager.applySilence(context, activeSchedId, activeSchedTitle, "SILENT")
                } else {
                    audioManager.ringerMode = savedRingerMode
                }
            } catch (e: Exception) {
                Log.e(TAG, "Failed to restore ringer mode after call: ${e.message}")
            }

            dismissEmergencyNotification(context)
        }
    }

    private fun showEmergencyNotification(context: Context, reason: String, number: String) {
        val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as? NotificationManager ?: return

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = NotificationChannel(
                EMERGENCY_CHANNEL_ID,
                "Emergency Calls",
                NotificationManager.IMPORTANCE_HIGH
            ).apply {
                description = "Alerts for VIP and repeat emergency call overrides"
            }
            nm.createNotificationChannel(channel)
        }

        val notif = NotificationCompat.Builder(context, EMERGENCY_CHANNEL_ID)
            .setSmallIcon(R.mipmap.ic_launcher)
            .setContentTitle("Emergency Call: $reason")
            .setContentText("Incoming call from $number bypassed silent mode.")
            .setPriority(NotificationCompat.PRIORITY_MAX)
            .setAutoCancel(true)
            .build()

        nm.notify(EMERGENCY_NOTIF_ID, notif)
    }

    private fun dismissEmergencyNotification(context: Context) {
        val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as? NotificationManager
        nm?.cancel(EMERGENCY_NOTIF_ID)
    }
}
