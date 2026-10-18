package com.example.silencesync

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.PowerManager
import android.util.Log

class ScheduleAlarmReceiver : BroadcastReceiver() {
    companion object {
        private const val TAG = "ScheduleAlarmReceiver"
    }

    override fun onReceive(context: Context, intent: Intent?) {
        if (intent == null) return
        val action = intent.action ?: return
        Log.d(TAG, "Received alarm action: $action")

        val powerManager = context.getSystemService(Context.POWER_SERVICE) as? PowerManager
        val wakeLock = powerManager?.newWakeLock(
            PowerManager.PARTIAL_WAKE_LOCK,
            "silencesync:ScheduleAlarmReceiver"
        )?.apply {
            acquire(5000)
        }

        try {
            val scheduleId = intent.getStringExtra(AlarmHelper.EXTRA_SCHEDULE_ID) ?: ""
            val scheduleTitle = intent.getStringExtra(AlarmHelper.EXTRA_SCHEDULE_TITLE) ?: "Routine"
            val silenceMode = intent.getStringExtra(AlarmHelper.EXTRA_SILENCE_MODE) ?: "SILENT"

            when (action) {
                AlarmHelper.ACTION_START -> {
                    Log.d(TAG, "Starting silence routine: '$scheduleTitle' ($silenceMode)")
                    SoundManager.applySilence(context, scheduleId, scheduleTitle, silenceMode)
                    AlarmHelper.rescheduleAll(context)
                }
                AlarmHelper.ACTION_END -> {
                    Log.d(TAG, "Ending silence routine: '$scheduleTitle'")
                    SoundManager.restoreSound(context)
                    AlarmHelper.rescheduleAll(context)
                }
                AlarmHelper.ACTION_RESTORE_SOUND -> {
                    Log.d(TAG, "User clicked quick restore sound button")
                    SoundManager.restoreSound(context)
                }
            }
            SilenceSyncForegroundService.updateNotification(context)
        } finally {
            if (wakeLock?.isHeld == true) {
                wakeLock.release()
            }
        }
    }
}
