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
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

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

        // Per-call tracking
        private var currentIncomingNumber: String = ""
        private var wasAnswered: Boolean = false
        private var currentOverrideReason: String? = null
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
                currentIncomingNumber = incomingNumber
                wasAnswered = false
                currentOverrideReason = null
                handleIncomingRinging(context, audioManager, prefs, incomingNumber)
            }
            TelephonyManager.EXTRA_STATE_OFFHOOK -> {
                wasAnswered = true
                Log.d(TAG, "Call answered by user: $currentIncomingNumber")
            }
            TelephonyManager.EXTRA_STATE_IDLE -> {
                handleCallEnded(context, audioManager, prefs)
            }
        }
    }

    private fun getSafeInt(prefs: android.content.SharedPreferences, key: String, defaultVal: Int): Int {
        return try {
            val v = prefs.all[key]
            when (v) {
                is Number -> v.toInt()
                is String -> v.toIntOrNull() ?: defaultVal
                else -> defaultVal
            }
        } catch (_: Exception) { defaultVal }
    }

    private fun numbersMatch(num1: String, num2: String): Boolean {
        if (num1.isEmpty() || num2.isEmpty()) return false
        if (num1 == num2) return true
        val c1 = num1.takeLast(10)
        val c2 = num2.takeLast(10)
        if (c1.length >= 7 && c2.length >= 7) {
            return c1 == c2 || c1.endsWith(c2) || c2.endsWith(c1)
        }
        return false
    }

    private fun handleIncomingRinging(
        context: Context,
        audioManager: AudioManager,
        prefs: android.content.SharedPreferences,
        incomingNumber: String
    ) {
        val now = System.currentTimeMillis()
        val repeatEnabled = prefs.getBoolean("flutter.silencesync_repeat_calls_enabled", true)
        val repeatWindowMins = getSafeInt(prefs, "flutter.silencesync_repeat_window_minutes", 15)
        val requiredCount = getSafeInt(prefs, "flutter.silencesync_repeat_required_count", 2)
        val vipBypassEnabled = prefs.getBoolean("flutter.silencesync_vip_bypass_enabled", true)
        val priorityCallingEnabled = prefs.getBoolean("flutter.silencesync_priority_calling_enabled", true)
        val vipJson = prefs.getString("flutter.silencesync_vip_contacts", null)

        val cleanIncoming = incomingNumber.replace(Regex("[^0-9]"), "")

        // 1. Check VIP and Priority Match
        var matchedVipName: String? = null
        var matchedVipTag: String? = null
        var isFavoriteOrFamily = false

        if (vipBypassEnabled && !vipJson.isNullOrEmpty() && cleanIncoming.isNotEmpty()) {
            try {
                val array = JSONArray(vipJson)
                for (i in 0 until array.length()) {
                    val obj = array.getJSONObject(i)
                    val isEnabled = obj.optBoolean("isEnabled", true)
                    if (!isEnabled) continue

                    val vipPhone = obj.optString("phoneNumber", "").replace(Regex("[^0-9]"), "")
                    if (vipPhone.isNotEmpty()) {
                        if (numbersMatch(cleanIncoming, vipPhone)) {
                            matchedVipName = obj.optString("name", "VIP Contact")
                            matchedVipTag = obj.optString("relationshipTag", "Family")
                            val isFav = obj.optBoolean("isFavorite", false)
                            isFavoriteOrFamily = isFav || matchedVipTag.equals("Family", ignoreCase = true) || matchedVipTag.equals("Spouse", ignoreCase = true)
                            break
                        }
                    }
                }
            } catch (e: Exception) {
                Log.e(TAG, "Error parsing VIP contacts: ${e.message}")
            }
        }

        // 2. Check Repeat Caller Threshold using persistent sliding window
        var isRepeatThresholdMet = false
        var repeatCountForCaller = 1
        val windowMillis = repeatWindowMins * 60 * 1000L

        val recentCallsJson = prefs.getString("flutter.silencesync_recent_calls_native", "[]") ?: "[]"
        val updatedCallsArray = JSONArray()

        try {
            val existingCalls = JSONArray(recentCallsJson)
            for (i in 0 until existingCalls.length()) {
                val callObj = existingCalls.optJSONObject(i) ?: continue
                val callTime = callObj.optLong("time", 0L)
                val callNum = callObj.optString("number", "")

                if ((now - callTime) <= windowMillis) {
                    updatedCallsArray.put(callObj)
                    if (cleanIncoming.isNotEmpty() && numbersMatch(cleanIncoming, callNum)) {
                        repeatCountForCaller++
                    } else if (cleanIncoming.isEmpty() && callNum.isEmpty()) {
                        repeatCountForCaller++
                    }
                }
            }
        } catch (e: Exception) {
            Log.e(TAG, "Error parsing recent calls: ${e.message}")
        }

        // Record current call
        val currentCallObj = JSONObject().apply {
            put("number", cleanIncoming)
            put("time", now)
        }
        updatedCallsArray.put(currentCallObj)
        prefs.edit().putString("flutter.silencesync_recent_calls_native", updatedCallsArray.toString()).apply()

        callCountInWindow = repeatCountForCaller
        Log.i(TAG, "Incoming call from '$cleanIncoming'. Repeat count in $repeatWindowMins min: $repeatCountForCaller (required: $requiredCount)")

        if (repeatEnabled && repeatCountForCaller >= requiredCount) {
            isRepeatThresholdMet = true
        }

        // 3. Trigger Emergency Sound Override if VIP or Repeat Threshold
        if (matchedVipName != null || isRepeatThresholdMet) {
            val reason = if (matchedVipName != null) {
                "VIP Contact ($matchedVipName${if (matchedVipTag != null) " · $matchedVipTag" else ""})"
            } else {
                "Repeat Caller ($callCountInWindow calls in $repeatWindowMins min)"
            }
            currentOverrideReason = reason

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

                showEmergencyNotification(context, reason, incomingNumber.ifEmpty { cleanIncoming })
            } catch (e: Exception) {
                Log.e(TAG, "Failed to apply emergency ringer override: ${e.message}")
            }
        }
    }

    private fun handleCallEnded(
        context: Context,
        audioManager: AudioManager,
        prefs: android.content.SharedPreferences
    ) {
        val callerNum = currentIncomingNumber.ifEmpty { "Unknown Caller" }
        val isOverride = isEmergencyOverriding
        val reason = currentOverrideReason
        val wasMissed = !wasAnswered && callerNum.isNotEmpty()

        // 1. Log to full persistent call history
        try {
            val historyJson = prefs.getString("flutter.silencesync_call_history_full", "[]") ?: "[]"
            val array = JSONArray(historyJson)

            val entry = JSONObject().apply {
                put("id", "call_${System.currentTimeMillis()}")
                put("callerName", callerNum)
                put("phoneNumber", callerNum)
                put("type", if (isOverride) "emergencyOverride" else if (wasMissed) "missed" else "incoming")
                put("timestamp", SimpleDateFormat("yyyy-MM-dd'T'HH:mm:ss.SSS", Locale.US).format(Date()))
                put("bypassedSilentMode", isOverride)
                put("overrideReason", reason)
                put("isImportant", isOverride || callCountInWindow >= 2)
                put("repeatCountInWindow", if (callCountInWindow > 0) callCountInWindow else 1)
            }

            // Prepend new entry
            val newArray = JSONArray()
            newArray.put(entry)
            for (i in 0 until Math.min(array.length(), 99)) {
                newArray.put(array.get(i))
            }
            prefs.edit().putString("flutter.silencesync_call_history_full", newArray.toString()).apply()
            Log.d(TAG, "Saved call to history: ${entry.getString("type")}")
        } catch (e: Exception) {
            Log.e(TAG, "Error writing call history entry: ${e.message}")
        }

        // 2. Check if missed during active silence routine
        val activeSchedId = prefs.getString(AlarmHelper.KEY_ACTIVE_SCHEDULE_ID, null)
        val activeSchedTitle = prefs.getString(AlarmHelper.KEY_ACTIVE_SCHEDULE_TITLE, "Routine") ?: "Routine"

        if (wasMissed && activeSchedId != null && !isOverride) {
            try {
                val missedJson = prefs.getString("flutter.silencesync_missed_silent_calls", "[]") ?: "[]"
                val missedArray = JSONArray(missedJson)
                val missedObj = JSONObject().apply {
                    put("id", "missed_${System.currentTimeMillis()}")
                    put("callerName", callerNum)
                    put("phoneNumber", callerNum)
                    put("timestamp", SimpleDateFormat("yyyy-MM-dd'T'HH:mm:ss.SSS", Locale.US).format(Date()))
                    put("routineTitle", activeSchedTitle)
                }
                missedArray.put(missedObj)
                prefs.edit().putString("flutter.silencesync_missed_silent_calls", missedArray.toString()).apply()
                Log.d(TAG, "Recorded missed call during silent routine '$activeSchedTitle'")
            } catch (e: Exception) {
                Log.e(TAG, "Error recording missed silent call: ${e.message}")
            }
        }

        // 3. Restore ringer state after emergency override
        if (isEmergencyOverriding) {
            Log.i(TAG, "Call ended. Restoring pre-override ringer mode: $savedRingerMode")
            isEmergencyOverriding = false

            try {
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

        // Reset per-call variables
        currentIncomingNumber = ""
        wasAnswered = false
        currentOverrideReason = null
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
                enableVibration(true)
            }
            nm.createNotificationChannel(channel)
        }

        val notif = NotificationCompat.Builder(context, EMERGENCY_CHANNEL_ID)
            .setSmallIcon(R.mipmap.ic_launcher)
            .setContentTitle("Emergency Call: $reason")
            .setContentText("Incoming call from $number bypassed quiet mode.")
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
