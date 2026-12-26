package com.example.silencesync

import android.app.NotificationManager
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.media.AudioManager
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.provider.Telephony
import android.util.Log
import org.json.JSONArray

class SmsReceiver : BroadcastReceiver() {
    companion object {
        private const val TAG = "SmsReceiver"
        private const val PREFS_NAME = "FlutterSharedPreferences"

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
    }

    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action != Telephony.Sms.Intents.SMS_RECEIVED_ACTION) return

        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        val mutedContactsEnabled = prefs.getBoolean("flutter.silencesync_muted_contacts_enabled", true)
        val muteSmsEnabled = prefs.getBoolean("flutter.silencesync_muted_contacts_mute_sms", true)

        if (!mutedContactsEnabled || !muteSmsEnabled) return

        val mutedContactsJson = prefs.getString("flutter.silencesync_muted_contacts", null) ?: return

        try {
            val messages = Telephony.Sms.Intents.getMessagesFromIntent(intent) ?: return
            val audioManager = context.getSystemService(Context.AUDIO_SERVICE) as? AudioManager ?: return
            val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as? NotificationManager
            val hasDnd = SoundManager.hasDndAccess(context)

            for (sms in messages) {
                val sender = sms.originatingAddress ?: continue
                val cleanSender = sender.replace(Regex("[^0-9]"), "")
                if (cleanSender.isEmpty()) continue

                val array = JSONArray(mutedContactsJson)
                for (i in 0 until array.length()) {
                    val obj = array.getJSONObject(i)
                    if (!obj.optBoolean("isEnabled", true)) continue

                    val mutedPhone = obj.optString("phoneNumber", "").replace(Regex("[^0-9]"), "")
                    if (mutedPhone.isNotEmpty() && numbersMatch(cleanSender, mutedPhone)) {
                        val contactName = obj.optString("name", cleanSender)
                        Log.i(TAG, "Muting incoming SMS notification from muted contact: $contactName ($cleanSender)")

                        val prevRingerMode = audioManager.ringerMode
                        val prevNotifVol = audioManager.getStreamVolume(AudioManager.STREAM_NOTIFICATION)
                        val prevFilter = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M && hasDnd) {
                            nm?.currentInterruptionFilter ?: NotificationManager.INTERRUPTION_FILTER_ALL
                        } else {
                            NotificationManager.INTERRUPTION_FILTER_ALL
                        }

                        // Force silent whether routine / silent mode is ON or OFF
                        try {
                            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M && hasDnd) {
                                nm?.setInterruptionFilter(NotificationManager.INTERRUPTION_FILTER_NONE)
                            }
                        } catch (e: Exception) {
                            Log.w(TAG, "Error setting DND filter for SMS: ${e.message}")
                        }
                        try {
                            audioManager.ringerMode = AudioManager.RINGER_MODE_SILENT
                        } catch (e: Exception) {
                            Log.w(TAG, "Error setting RINGER_MODE_SILENT for SMS: ${e.message}")
                        }
                        try {
                            audioManager.adjustStreamVolume(AudioManager.STREAM_NOTIFICATION, AudioManager.ADJUST_MUTE, 0)
                            audioManager.setStreamVolume(AudioManager.STREAM_NOTIFICATION, 0, 0)
                        } catch (e: Exception) {
                            Log.w(TAG, "Error silencing STREAM_NOTIFICATION for SMS: ${e.message}")
                        }

                        // Restore previous audio after alert window ONLY if no muted call or active routine took over
                        Handler(Looper.getMainLooper()).postDelayed({
                            try {
                                val statePrefs = context.getSharedPreferences(AlarmHelper.PREFS_NAME, Context.MODE_PRIVATE)
                                val activeSchedId = statePrefs.getString(AlarmHelper.KEY_ACTIVE_SCHEDULE_ID, null)
                                val mutedCallActive = statePrefs.getBoolean(PhoneStateReceiver.KEY_MUTED_CALL_ACTIVE, false)
                                if (activeSchedId == null && !mutedCallActive) {
                                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M && SoundManager.hasDndAccess(context)) {
                                        nm?.setInterruptionFilter(prevFilter)
                                    }
                                    if (prevRingerMode == AudioManager.RINGER_MODE_NORMAL) {
                                        try {
                                            audioManager.adjustStreamVolume(AudioManager.STREAM_NOTIFICATION, AudioManager.ADJUST_UNMUTE, 0)
                                        } catch (_: Exception) {}
                                    }
                                    audioManager.ringerMode = prevRingerMode
                                    if (prevRingerMode == AudioManager.RINGER_MODE_NORMAL) {
                                        audioManager.setStreamVolume(AudioManager.STREAM_NOTIFICATION, prevNotifVol, 0)
                                    }
                                }
                            } catch (e: Exception) {
                                Log.e(TAG, "Error restoring volume after SMS: ${e.message}")
                            }
                        }, 4000L)

                        break
                    }
                }
            }
        } catch (e: Exception) {
            Log.e(TAG, "Error processing incoming SMS: ${e.message}")
        }
    }
}
