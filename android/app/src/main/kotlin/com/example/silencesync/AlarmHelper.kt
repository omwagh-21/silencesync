package com.example.silencesync

import android.app.AlarmManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.os.Build
import android.util.Log
import org.json.JSONArray
import org.json.JSONObject
import java.util.Calendar

object AlarmHelper {
    private const val TAG = "AlarmHelper"
    const val PREFS_NAME = "silencesync_prefs"
    const val KEY_SCHEDULES = "schedules_json"
    const val KEY_PREVIOUS_RINGER_MODE = "previous_ringer_mode"
    const val KEY_ACTIVE_SCHEDULE_ID = "active_schedule_id"
    const val KEY_ACTIVE_SCHEDULE_TITLE = "active_schedule_title"
    const val KEY_BACKGROUND_SERVICE_ENABLED = "background_service_enabled"

    const val ACTION_START = "com.example.silencesync.ACTION_SCHEDULE_START"
    const val ACTION_END = "com.example.silencesync.ACTION_SCHEDULE_END"
    const val ACTION_RESTORE_SOUND = "com.example.silencesync.ACTION_RESTORE_SOUND"

    const val EXTRA_SCHEDULE_ID = "extra_schedule_id"
    const val EXTRA_SCHEDULE_TITLE = "extra_schedule_title"
    const val EXTRA_SILENCE_MODE = "extra_silence_mode"

    fun isBackgroundServiceEnabled(context: Context): Boolean {
        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        return prefs.getBoolean(KEY_BACKGROUND_SERVICE_ENABLED, true)
    }

    fun setBackgroundServiceEnabled(context: Context, enabled: Boolean) {
        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        prefs.edit().putBoolean(KEY_BACKGROUND_SERVICE_ENABLED, enabled).apply()
        if (enabled) {
            SilenceSyncForegroundService.startService(context)
        } else {
            SilenceSyncForegroundService.stopService(context)
        }
    }

    fun saveSchedules(context: Context, schedulesJson: String) {
        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        prefs.edit().putString(KEY_SCHEDULES, schedulesJson).apply()
        rescheduleAll(context)
    }

    fun getSchedulesJson(context: Context): String {
        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        return prefs.getString(KEY_SCHEDULES, "[]") ?: "[]"
    }

    fun checkAndApplyCurrentSchedule(context: Context) {
        val jsonStr = getSchedulesJson(context)
        try {
            val jsonArray = JSONArray(jsonStr)
            val now = Calendar.getInstance()
            var activeSchedule: JSONObject? = null

            for (i in 0 until jsonArray.length()) {
                val item = jsonArray.getJSONObject(i)
                val isEnabled = item.optBoolean("isEnabled", true)
                if (!isEnabled) continue

                val startHour = item.getInt("startHour")
                val startMinute = item.getInt("startMinute")
                val endHour = item.getInt("endHour")
                val endMinute = item.getInt("endMinute")
                val repeatDays = parseDays(item.optJSONArray("repeatDays"))

                if (isTimeCurrentlyActive(now, startHour, startMinute, endHour, endMinute, repeatDays)) {
                    activeSchedule = item
                    break
                }
            }

            val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            val currentActiveId = prefs.getString(KEY_ACTIVE_SCHEDULE_ID, null)
            var stateChanged = false

            if (activeSchedule != null) {
                val newId = activeSchedule.getString("id")
                val title = activeSchedule.optString("title", "Routine")
                val silenceMode = activeSchedule.optString("mode", "SILENT")

                if (currentActiveId != newId) {
                    Log.d(TAG, "Applying active schedule via check: $title ($silenceMode)")
                    SoundManager.applySilence(context, newId, title, silenceMode)
                    stateChanged = true
                }
            } else {
                if (currentActiveId != null) {
                    Log.d(TAG, "Current schedule expired via check. Restoring sound...")
                    SoundManager.restoreSound(context)
                    stateChanged = true
                }
            }
            if (stateChanged) {
                SilenceSyncForegroundService.updateNotification(context)
            }
        } catch (e: Exception) {
            Log.e(TAG, "Error checking active schedule: ${e.message}", e)
        }
    }

    fun rescheduleAll(context: Context) {
        val jsonStr = getSchedulesJson(context)
        try {
            val jsonArray = JSONArray(jsonStr)
            val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as? AlarmManager ?: return

            // Check if any schedule should currently be active
            val now = Calendar.getInstance()
            var currentlyActiveSchedule: JSONObject? = null

            for (i in 0 until jsonArray.length()) {
                val item = jsonArray.getJSONObject(i)
                val isEnabled = item.optBoolean("isEnabled", true)
                if (!isEnabled) {
                    cancelScheduleAlarms(context, alarmManager, item.getString("id"))
                    continue
                }

                val id = item.getString("id")
                val title = item.optString("title", "Routine")
                val startHour = item.getInt("startHour")
                val startMinute = item.getInt("startMinute")
                val endHour = item.getInt("endHour")
                val endMinute = item.getInt("endMinute")
                val silenceMode = item.optString("mode", "SILENT")
                val repeatDays = parseDays(item.optJSONArray("repeatDays"))

                if (isTimeCurrentlyActive(now, startHour, startMinute, endHour, endMinute, repeatDays)) {
                    currentlyActiveSchedule = item
                }

                // Schedule upcoming START alarm
                val nextStartCal = getNextOccurrence(now, startHour, startMinute, repeatDays, mustBeFuture = true)
                scheduleExactAlarm(context, alarmManager, id, title, silenceMode, nextStartCal.timeInMillis, true)

                // Schedule upcoming END alarm
                val nextEndCal = getNextEndOccurrence(now, startHour, startMinute, endHour, endMinute, repeatDays)
                scheduleExactAlarm(context, alarmManager, id, title, silenceMode, nextEndCal.timeInMillis, false)
            }

            // If we found an active schedule right now, trigger silence mode only if not already active
            val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            val currentActiveId = prefs.getString(KEY_ACTIVE_SCHEDULE_ID, null)
            if (currentlyActiveSchedule != null) {
                val silenceMode = currentlyActiveSchedule.optString("mode", "SILENT")
                val title = currentlyActiveSchedule.optString("title", "Routine")
                val id = currentlyActiveSchedule.getString("id")
                if (currentActiveId != id) {
                    Log.d(TAG, "Current time is within active schedule: $title")
                    SoundManager.applySilence(context, id, title, silenceMode)
                }
            } else if (currentActiveId != null) {
                SoundManager.restoreSound(context)
            }

            SilenceSyncForegroundService.updateNotification(context)
        } catch (e: Exception) {
            Log.e(TAG, "Error rescheduling alarms: ${e.message}", e)
        }
    }

    private fun scheduleExactAlarm(
        context: Context,
        alarmManager: AlarmManager,
        id: String,
        title: String,
        silenceMode: String,
        triggerAtMillis: Long,
        isStart: Boolean
    ) {
        val action = if (isStart) ACTION_START else ACTION_END
        val requestCode = generateRequestCode(id, isStart)

        val intent = Intent(context, ScheduleAlarmReceiver::class.java).apply {
            this.action = action
            putExtra(EXTRA_SCHEDULE_ID, id)
            putExtra(EXTRA_SCHEDULE_TITLE, title)
            putExtra(EXTRA_SILENCE_MODE, silenceMode)
        }

        val flags = PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        val pendingIntent = PendingIntent.getBroadcast(context, requestCode, intent, flags)

        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                alarmManager.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, triggerAtMillis, pendingIntent)
            } else {
                alarmManager.setExact(AlarmManager.RTC_WAKEUP, triggerAtMillis, pendingIntent)
            }
            Log.d(TAG, "Scheduled ${if (isStart) "START" else "END"} for '$title' at ${java.util.Date(triggerAtMillis)}")
        } catch (e: SecurityException) {
            Log.w(TAG, "Cannot schedule exact alarm without permission, falling back to set(): ${e.message}")
            alarmManager.set(AlarmManager.RTC_WAKEUP, triggerAtMillis, pendingIntent)
        }
    }

    fun cancelScheduleAlarms(context: Context, alarmManager: AlarmManager, id: String) {
        for (isStart in listOf(true, false)) {
            val action = if (isStart) ACTION_START else ACTION_END
            val requestCode = generateRequestCode(id, isStart)
            val intent = Intent(context, ScheduleAlarmReceiver::class.java).apply {
                this.action = action
            }
            val pendingIntent = PendingIntent.getBroadcast(
                context,
                requestCode,
                intent,
                PendingIntent.FLAG_NO_CREATE or PendingIntent.FLAG_IMMUTABLE
            )
            if (pendingIntent != null) {
                alarmManager.cancel(pendingIntent)
                pendingIntent.cancel()
            }
        }
    }

    private fun generateRequestCode(id: String, isStart: Boolean): Int {
        val base = id.hashCode() and 0x7FFFFFFF
        return if (isStart) base % 1000000 else (base % 1000000) + 1000000
    }

    private fun parseDays(arr: JSONArray?): List<Int> {
        val list = mutableListOf<Int>()
        if (arr == null) return list
        for (i in 0 until arr.length()) {
            list.add(arr.getInt(i)) // 1 = Monday, 7 = Sunday
        }
        return list
    }

    fun isTimeCurrentlyActive(
        now: Calendar,
        startHour: Int,
        startMinute: Int,
        endHour: Int,
        endMinute: Int,
        repeatDays: List<Int>
    ): Boolean {
        val currentIsoDay = toIsoDayOfWeek(now.get(Calendar.DAY_OF_WEEK))
        val currentMinutes = now.get(Calendar.HOUR_OF_DAY) * 60 + now.get(Calendar.MINUTE)
        val startMinutes = startHour * 60 + startMinute
        val endMinutes = endHour * 60 + endMinute

        if (startMinutes <= endMinutes) {
            // Same day schedule (e.g. 09:00 to 17:00)
            val dayMatches = repeatDays.isEmpty() || repeatDays.contains(currentIsoDay)
            return dayMatches && currentMinutes in startMinutes until endMinutes
        } else {
            // Overnight schedule (e.g. 22:00 to 07:00)
            // Active if:
            // Case A: started today after startMinutes
            val dayMatchesToday = repeatDays.isEmpty() || repeatDays.contains(currentIsoDay)
            if (dayMatchesToday && currentMinutes >= startMinutes) return true

            // Case B: started yesterday and ends today before endMinutes
            val yesterdayIsoDay = if (currentIsoDay == 1) 7 else currentIsoDay - 1
            val dayMatchesYesterday = repeatDays.isEmpty() || repeatDays.contains(yesterdayIsoDay)
            if (dayMatchesYesterday && currentMinutes < endMinutes) return true

            return false
        }
    }

    private fun getNextOccurrence(
        now: Calendar,
        hour: Int,
        minute: Int,
        repeatDays: List<Int>,
        mustBeFuture: Boolean
    ): Calendar {
        val target = Calendar.getInstance().apply {
            timeInMillis = now.timeInMillis
            set(Calendar.HOUR_OF_DAY, hour)
            set(Calendar.MINUTE, minute)
            set(Calendar.SECOND, 0)
            set(Calendar.MILLISECOND, 0)
        }

        for (dayOffset in 0..7) {
            val candidate = (target.clone() as Calendar).apply {
                add(Calendar.DAY_OF_YEAR, dayOffset)
            }
            val isoDay = toIsoDayOfWeek(candidate.get(Calendar.DAY_OF_WEEK))
            val isDayAllowed = repeatDays.isEmpty() || repeatDays.contains(isoDay)

            if (isDayAllowed) {
                if (!mustBeFuture || candidate.timeInMillis > now.timeInMillis) {
                    return candidate
                }
            }
        }

        // Fallback: 1 day later
        target.add(Calendar.DAY_OF_YEAR, 1)
        return target
    }

    private fun getNextEndOccurrence(
        now: Calendar,
        startHour: Int,
        startMinute: Int,
        endHour: Int,
        endMinute: Int,
        repeatDays: List<Int>
    ): Calendar {
        val startMinutes = startHour * 60 + startMinute
        val endMinutes = endHour * 60 + endMinute
        val isOvernight = endMinutes <= startMinutes

        // If currently in active window, next end is today (or tomorrow if overnight)
        if (isTimeCurrentlyActive(now, startHour, startMinute, endHour, endMinute, repeatDays)) {
            val endCal = Calendar.getInstance().apply {
                timeInMillis = now.timeInMillis
                set(Calendar.HOUR_OF_DAY, endHour)
                set(Calendar.MINUTE, endMinute)
                set(Calendar.SECOND, 0)
                set(Calendar.MILLISECOND, 0)
            }
            if (isOvernight && (now.get(Calendar.HOUR_OF_DAY) * 60 + now.get(Calendar.MINUTE)) >= startMinutes) {
                endCal.add(Calendar.DAY_OF_YEAR, 1)
            }
            return endCal
        }

        // Otherwise, end time is paired with the next start time
        val nextStart = getNextOccurrence(now, startHour, startMinute, repeatDays, mustBeFuture = true)
        val endCal = (nextStart.clone() as Calendar).apply {
            set(Calendar.HOUR_OF_DAY, endHour)
            set(Calendar.MINUTE, endMinute)
        }
        if (isOvernight) {
            endCal.add(Calendar.DAY_OF_YEAR, 1)
        }
        return endCal
    }

    // Convert java.util.Calendar.DAY_OF_WEEK (Sunday=1, Monday=2..Saturday=7) to ISO (Monday=1..Sunday=7)
    fun toIsoDayOfWeek(calendarDay: Int): Int {
        return when (calendarDay) {
            Calendar.MONDAY -> 1
            Calendar.TUESDAY -> 2
            Calendar.WEDNESDAY -> 3
            Calendar.THURSDAY -> 4
            Calendar.FRIDAY -> 5
            Calendar.SATURDAY -> 6
            Calendar.SUNDAY -> 7
            else -> 1
        }
    }
}
