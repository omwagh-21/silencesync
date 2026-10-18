package com.example.silencesync

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.PowerManager
import android.util.Log

class BootReceiver : BroadcastReceiver() {
    companion object {
        private const val TAG = "BootReceiver"
    }

    override fun onReceive(context: Context, intent: Intent?) {
        val action = intent?.action ?: return
        Log.d(TAG, "Device state changed: $action. Rescheduling all silence routines...")

        val powerManager = context.getSystemService(Context.POWER_SERVICE) as? PowerManager
        val wakeLock = powerManager?.newWakeLock(
            PowerManager.PARTIAL_WAKE_LOCK,
            "silencesync:BootReceiver"
        )?.apply {
            acquire(5000)
        }

        try {
            AlarmHelper.rescheduleAll(context)
            if (AlarmHelper.isBackgroundServiceEnabled(context)) {
                Log.d(TAG, "Restarting SilenceSyncForegroundService on device boot/state change...")
                SilenceSyncForegroundService.startService(context)
            }
        } finally {
            if (wakeLock?.isHeld == true) {
                wakeLock.release()
            }
        }
    }
}
