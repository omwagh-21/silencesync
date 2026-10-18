package com.example.silencesync

import android.Manifest
import android.app.AlarmManager
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.location.Location
import android.location.LocationListener
import android.location.LocationManager
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.Looper
import android.os.PowerManager
import android.provider.CalendarContract
import android.provider.Settings
import androidx.core.app.NotificationManagerCompat
import androidx.core.content.ContextCompat
import android.app.Activity
import androidx.core.app.ActivityCompat
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.embedding.engine.plugins.activity.ActivityAware
import io.flutter.embedding.engine.plugins.activity.ActivityPluginBinding
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.PluginRegistry

class SoundSchedulerPlugin : FlutterPlugin, MethodChannel.MethodCallHandler, ActivityAware, PluginRegistry.RequestPermissionsResultListener {
    companion object {
        const val CHANNEL_NAME = "com.example.silencesync/sound_scheduler"
        const val LOCATION_PERMISSION_REQ_CODE = 2001
        const val CALENDAR_PERMISSION_REQ_CODE = 2002
        const val PHONE_PERMISSION_REQ_CODE = 2003
    }

    private var context: Context? = null
    private var activity: Activity? = null
    private var activityBinding: ActivityPluginBinding? = null
    private var pendingPermissionResult: MethodChannel.Result? = null
    private var channel: MethodChannel? = null
    private var locationListener: LocationListener? = null

    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        context = binding.applicationContext
        channel = MethodChannel(binding.binaryMessenger, CHANNEL_NAME)
        channel?.setMethodCallHandler(this)
    }

    override fun onAttachedToActivity(binding: ActivityPluginBinding) {
        activity = binding.activity
        activityBinding = binding
        binding.addRequestPermissionsResultListener(this)
    }

    override fun onDetachedFromActivityForConfigChanges() {
        activityBinding?.removeRequestPermissionsResultListener(this)
        activityBinding = null
        activity = null
    }

    override fun onReattachedToActivityForConfigChanges(binding: ActivityPluginBinding) {
        activity = binding.activity
        activityBinding = binding
        binding.addRequestPermissionsResultListener(this)
    }

    override fun onDetachedFromActivity() {
        activityBinding?.removeRequestPermissionsResultListener(this)
        activityBinding = null
        activity = null
        pendingPermissionResult?.success(false)
        pendingPermissionResult = null
    }

    override fun onRequestPermissionsResult(requestCode: Int, permissions: Array<out String>, grantResults: IntArray): Boolean {
        if (requestCode == LOCATION_PERMISSION_REQ_CODE) {
            val ctx = context
            val fine = if (ctx != null) ContextCompat.checkSelfPermission(ctx, Manifest.permission.ACCESS_FINE_LOCATION) == PackageManager.PERMISSION_GRANTED else false
            val coarse = if (ctx != null) ContextCompat.checkSelfPermission(ctx, Manifest.permission.ACCESS_COARSE_LOCATION) == PackageManager.PERMISSION_GRANTED else false
            val granted = fine || coarse || (grantResults.isNotEmpty() && grantResults.any { it == PackageManager.PERMISSION_GRANTED })
            pendingPermissionResult?.success(granted)
            pendingPermissionResult = null
            return true
        } else if (requestCode == CALENDAR_PERMISSION_REQ_CODE) {
            val ctx = context
            val granted = if (ctx != null) ContextCompat.checkSelfPermission(ctx, Manifest.permission.READ_CALENDAR) == PackageManager.PERMISSION_GRANTED else false
            val resultGranted = granted || (grantResults.isNotEmpty() && grantResults.any { it == PackageManager.PERMISSION_GRANTED })
            pendingPermissionResult?.success(resultGranted)
            pendingPermissionResult = null
            return true
        } else if (requestCode == PHONE_PERMISSION_REQ_CODE) {
            val ctx = context
            val granted = if (ctx != null) ContextCompat.checkSelfPermission(ctx, Manifest.permission.READ_PHONE_STATE) == PackageManager.PERMISSION_GRANTED else false
            val resultGranted = granted || (grantResults.isNotEmpty() && grantResults.any { it == PackageManager.PERMISSION_GRANTED })
            pendingPermissionResult?.success(resultGranted)
            pendingPermissionResult = null
            return true
        }
        return false
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        val lm = context?.getSystemService(Context.LOCATION_SERVICE) as? LocationManager
        locationListener?.let { lm?.removeUpdates(it) }
        locationListener = null
        channel?.setMethodCallHandler(null)
        channel = null
        context = null
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        val ctx = context
        if (ctx == null) {
            result.error("NO_CONTEXT", "Application context is null", null)
            return
        }

        when (call.method) {
            "isDndAccessGranted" -> {
                result.success(SoundManager.hasDndAccess(ctx))
            }

            "requestDndAccess" -> {
                try {
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                        val intent = Intent(Settings.ACTION_NOTIFICATION_POLICY_ACCESS_SETTINGS).apply {
                            flags = Intent.FLAG_ACTIVITY_NEW_TASK
                        }
                        ctx.startActivity(intent)
                        result.success(true)
                    } else {
                        result.success(true)
                    }
                } catch (e: Exception) {
                    result.error("INTENT_ERROR", e.message, null)
                }
            }

            "canScheduleExactAlarms" -> {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                    val alarmManager = ctx.getSystemService(Context.ALARM_SERVICE) as? AlarmManager
                    result.success(alarmManager?.canScheduleExactAlarms() ?: true)
                } else {
                    result.success(true)
                }
            }

            "requestExactAlarmPermission" -> {
                try {
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                        val intent = Intent(Settings.ACTION_REQUEST_SCHEDULE_EXACT_ALARM).apply {
                            data = Uri.parse("package:${ctx.packageName}")
                            flags = Intent.FLAG_ACTIVITY_NEW_TASK
                        }
                        ctx.startActivity(intent)
                        result.success(true)
                    } else {
                        result.success(true)
                    }
                } catch (e: Exception) {
                    result.error("INTENT_ERROR", e.message, null)
                }
            }

            "isIgnoringBatteryOptimizations" -> {
                val powerManager = ctx.getSystemService(Context.POWER_SERVICE) as? PowerManager
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                    result.success(powerManager?.isIgnoringBatteryOptimizations(ctx.packageName) ?: false)
                } else {
                    result.success(true)
                }
            }

            "requestIgnoreBatteryOptimizations" -> {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                    try {
                        val intent = Intent(Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS).apply {
                            data = Uri.parse("package:${ctx.packageName}")
                            flags = Intent.FLAG_ACTIVITY_NEW_TASK
                        }
                        ctx.startActivity(intent)
                        result.success(true)
                    } catch (e: Exception) {
                        try {
                            val fallbackIntent = Intent(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS).apply {
                                flags = Intent.FLAG_ACTIVITY_NEW_TASK
                            }
                            ctx.startActivity(fallbackIntent)
                            result.success(true)
                        } catch (e2: Exception) {
                            result.error("INTENT_ERROR", e2.message, null)
                        }
                    }
                } else {
                    result.success(true)
                }
            }

            "isNotificationPermissionGranted" -> {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                    val granted = ContextCompat.checkSelfPermission(
                        ctx,
                        Manifest.permission.POST_NOTIFICATIONS
                    ) == PackageManager.PERMISSION_GRANTED
                    result.success(granted)
                } else {
                    val notificationManager = NotificationManagerCompat.from(ctx)
                    result.success(notificationManager.areNotificationsEnabled())
                }
            }

            "requestNotificationPermission" -> {
                try {
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                        val intent = Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS).apply {
                            putExtra(Settings.EXTRA_APP_PACKAGE, ctx.packageName)
                            flags = Intent.FLAG_ACTIVITY_NEW_TASK
                        }
                        ctx.startActivity(intent)
                        result.success(true)
                    } else {
                        val intent = Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS).apply {
                            data = Uri.parse("package:${ctx.packageName}")
                            flags = Intent.FLAG_ACTIVITY_NEW_TASK
                        }
                        ctx.startActivity(intent)
                        result.success(true)
                    }
                } catch (e: Exception) {
                    result.error("INTENT_ERROR", e.message, null)
                }
            }

            "isBackgroundServiceRunning" -> {
                result.success(SilenceSyncForegroundService.isRunning)
            }

            "isBackgroundServiceEnabled" -> {
                result.success(AlarmHelper.isBackgroundServiceEnabled(ctx))
            }

            "setBackgroundServiceEnabled" -> {
                val enabled = call.argument<Boolean>("enabled") ?: true
                AlarmHelper.setBackgroundServiceEnabled(ctx, enabled)
                result.success(true)
            }

            "openAppDetailsSettings" -> {
                try {
                    val intent = Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS).apply {
                        data = Uri.parse("package:${ctx.packageName}")
                        flags = Intent.FLAG_ACTIVITY_NEW_TASK
                    }
                    ctx.startActivity(intent)
                    result.success(true)
                } catch (e: Exception) {
                    result.error("INTENT_ERROR", e.message, null)
                }
            }

            "checkAndApplyScheduleNow" -> {
                AlarmHelper.checkAndApplyCurrentSchedule(ctx)
                AlarmHelper.rescheduleAll(ctx)
                result.success(true)
            }

            "getBackgroundReliabilityStatus" -> {
                val powerManager = ctx.getSystemService(Context.POWER_SERVICE) as? PowerManager
                val isBatteryIgnored = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                    powerManager?.isIgnoringBatteryOptimizations(ctx.packageName) ?: false
                } else {
                    true
                }

                val canExact = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                    val alarmManager = ctx.getSystemService(Context.ALARM_SERVICE) as? AlarmManager
                    alarmManager?.canScheduleExactAlarms() ?: true
                } else {
                    true
                }

                val hasNotification = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                    ContextCompat.checkSelfPermission(
                        ctx,
                        Manifest.permission.POST_NOTIFICATIONS
                    ) == PackageManager.PERMISSION_GRANTED
                } else {
                    NotificationManagerCompat.from(ctx).areNotificationsEnabled()
                }

                val hasFineLoc = ContextCompat.checkSelfPermission(
                    ctx,
                    Manifest.permission.ACCESS_FINE_LOCATION
                ) == PackageManager.PERMISSION_GRANTED
                val hasCoarseLoc = ContextCompat.checkSelfPermission(
                    ctx,
                    Manifest.permission.ACCESS_COARSE_LOCATION
                ) == PackageManager.PERMISSION_GRANTED

                val statusMap = mapOf(
                    "hasDndAccess" to SoundManager.hasDndAccess(ctx),
                    "isBatteryOptimizationIgnored" to isBatteryIgnored,
                    "canScheduleExactAlarms" to canExact,
                    "hasNotificationPermission" to hasNotification,
                    "hasLocationPermission" to (hasFineLoc || hasCoarseLoc),
                    "isBackgroundServiceRunning" to SilenceSyncForegroundService.isRunning,
                    "isBackgroundServiceEnabled" to AlarmHelper.isBackgroundServiceEnabled(ctx)
                )
                result.success(statusMap)
            }

            "getCurrentRingerMode" -> {
                result.success(SoundManager.getCurrentRingerMode(ctx))
            }

            "setRingerMode" -> {
                val mode = call.argument<String>("mode") ?: "NORMAL"
                val success = SoundManager.setImmediateRingerMode(ctx, mode)
                result.success(success)
            }

            "restoreSound" -> {
                val success = SoundManager.restoreSound(ctx)
                result.success(success)
            }

            "syncSchedules" -> {
                val schedulesJson = call.argument<String>("schedulesJson") ?: "[]"
                AlarmHelper.saveSchedules(ctx, schedulesJson)
                if (AlarmHelper.isBackgroundServiceEnabled(ctx)) {
                    SilenceSyncForegroundService.startService(ctx)
                }
                result.success(true)
            }

            "getActiveScheduleState" -> {
                val prefs = ctx.getSharedPreferences(AlarmHelper.PREFS_NAME, Context.MODE_PRIVATE)
                val activeId = prefs.getString(AlarmHelper.KEY_ACTIVE_SCHEDULE_ID, null)
                val activeTitle = prefs.getString(AlarmHelper.KEY_ACTIVE_SCHEDULE_TITLE, null)
                val ringerMode = SoundManager.getCurrentRingerMode(ctx)

                val map = mapOf(
                    "isActive" to (activeId != null),
                    "activeId" to activeId,
                    "activeTitle" to activeTitle,
                    "ringerMode" to ringerMode,
                    "hasDndAccess" to SoundManager.hasDndAccess(ctx)
                )
                result.success(map)
            }

            "isLocationPermissionGranted" -> {
                val fine = ContextCompat.checkSelfPermission(ctx, Manifest.permission.ACCESS_FINE_LOCATION) == PackageManager.PERMISSION_GRANTED
                val coarse = ContextCompat.checkSelfPermission(ctx, Manifest.permission.ACCESS_COARSE_LOCATION) == PackageManager.PERMISSION_GRANTED
                result.success(fine || coarse)
            }

            "requestLocationPermission" -> {
                val act = activity
                if (act != null) {
                    val fine = ContextCompat.checkSelfPermission(act, Manifest.permission.ACCESS_FINE_LOCATION) == PackageManager.PERMISSION_GRANTED
                    val coarse = ContextCompat.checkSelfPermission(act, Manifest.permission.ACCESS_COARSE_LOCATION) == PackageManager.PERMISSION_GRANTED
                    if (fine || coarse) {
                        result.success(true)
                        return
                    }
                    pendingPermissionResult = result
                    ActivityCompat.requestPermissions(
                        act,
                        arrayOf(
                            Manifest.permission.ACCESS_FINE_LOCATION,
                            Manifest.permission.ACCESS_COARSE_LOCATION
                        ),
                        LOCATION_PERMISSION_REQ_CODE
                    )
                } else {
                    try {
                        val intent = Intent(Settings.ACTION_LOCATION_SOURCE_SETTINGS).apply {
                            flags = Intent.FLAG_ACTIVITY_NEW_TASK
                        }
                        ctx.startActivity(intent)
                        result.success(true)
                    } catch (e: Exception) {
                        try {
                            val appIntent = Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS).apply {
                                data = Uri.parse("package:${ctx.packageName}")
                                flags = Intent.FLAG_ACTIVITY_NEW_TASK
                            }
                            ctx.startActivity(appIntent)
                            result.success(true)
                        } catch (e2: Exception) {
                            result.error("INTENT_ERROR", e2.message, null)
                        }
                    }
                }
            }

            "isLocationServiceEnabled" -> {
                val locationManager = ctx.getSystemService(Context.LOCATION_SERVICE) as? LocationManager
                val isEnabled = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
                    locationManager?.isLocationEnabled ?: false
                } else {
                    (locationManager?.isProviderEnabled(LocationManager.GPS_PROVIDER) == true) ||
                    (locationManager?.isProviderEnabled(LocationManager.NETWORK_PROVIDER) == true)
                }
                result.success(isEnabled)
            }

            "openLocationSettings" -> {
                try {
                    val intent = Intent(Settings.ACTION_LOCATION_SOURCE_SETTINGS).apply {
                        flags = Intent.FLAG_ACTIVITY_NEW_TASK
                    }
                    ctx.startActivity(intent)
                    result.success(true)
                } catch (e: Exception) {
                    result.error("INTENT_ERROR", e.message, null)
                }
            }

            "getCurrentLocation" -> {
                try {
                    val locationManager = ctx.getSystemService(Context.LOCATION_SERVICE) as? LocationManager
                    val hasFine = ContextCompat.checkSelfPermission(ctx, Manifest.permission.ACCESS_FINE_LOCATION) == PackageManager.PERMISSION_GRANTED
                    val hasCoarse = ContextCompat.checkSelfPermission(ctx, Manifest.permission.ACCESS_COARSE_LOCATION) == PackageManager.PERMISSION_GRANTED

                    if (!hasFine && !hasCoarse) {
                        result.success(null)
                        return
                    }

                    var bestLocation: Location? = null
                    val providers = locationManager?.getProviders(true) ?: emptyList()
                    for (provider in providers) {
                        val l = try { locationManager?.getLastKnownLocation(provider) } catch (_: SecurityException) { null } ?: continue
                        if (bestLocation == null || l.accuracy < bestLocation.accuracy) {
                            bestLocation = l
                        }
                    }

                    if (bestLocation != null) {
                        result.success(mapOf(
                            "latitude" to bestLocation.latitude,
                            "longitude" to bestLocation.longitude,
                            "accuracy" to bestLocation.accuracy.toDouble(),
                            "provider" to (bestLocation.provider ?: "gps")
                        ))
                    } else {
                        result.success(null)
                    }
                } catch (e: Exception) {
                    result.error("LOCATION_ERROR", e.message, null)
                }
            }

            "startLocationMonitoring" -> {
                try {
                    val locationManager = ctx.getSystemService(Context.LOCATION_SERVICE) as? LocationManager
                    val hasFine = ContextCompat.checkSelfPermission(ctx, Manifest.permission.ACCESS_FINE_LOCATION) == PackageManager.PERMISSION_GRANTED
                    val hasCoarse = ContextCompat.checkSelfPermission(ctx, Manifest.permission.ACCESS_COARSE_LOCATION) == PackageManager.PERMISSION_GRANTED

                    if (!hasFine && !hasCoarse) {
                        result.success(false)
                        return
                    }

                    val provider = when {
                        locationManager?.isProviderEnabled(LocationManager.GPS_PROVIDER) == true -> LocationManager.GPS_PROVIDER
                        locationManager?.isProviderEnabled(LocationManager.NETWORK_PROVIDER) == true -> LocationManager.NETWORK_PROVIDER
                        else -> null
                    }

                    if (provider != null) {
                        locationListener?.let { locationManager?.removeUpdates(it) }
                        val listener = object : LocationListener {
                            override fun onLocationChanged(location: Location) {
                                channel?.invokeMethod("onLocationChanged", mapOf(
                                    "latitude" to location.latitude,
                                    "longitude" to location.longitude,
                                    "accuracy" to location.accuracy.toDouble()
                                ))
                            }
                            @Deprecated("Deprecated in Java")
                            override fun onStatusChanged(p: String?, s: Int, e: Bundle?) {}
                            override fun onProviderEnabled(p: String) {}
                            override fun onProviderDisabled(p: String) {}
                        }
                        locationListener = listener
                        locationManager?.requestLocationUpdates(
                            provider,
                            10000L,
                            10f,
                            listener,
                            Looper.getMainLooper()
                        )
                        result.success(true)
                    } else {
                        result.success(false)
                    }
                } catch (e: Exception) {
                    result.error("LOCATION_ERROR", e.message, null)
                }
            }

            "stopLocationMonitoring" -> {
                val locationManager = ctx.getSystemService(Context.LOCATION_SERVICE) as? LocationManager
                locationListener?.let { locationManager?.removeUpdates(it) }
                locationListener = null
                result.success(true)
            }

            "isCalendarPermissionGranted" -> {
                val granted = ContextCompat.checkSelfPermission(
                    ctx,
                    Manifest.permission.READ_CALENDAR
                ) == PackageManager.PERMISSION_GRANTED
                result.success(granted)
            }

            "requestCalendarPermission" -> {
                val act = activity
                if (act != null) {
                    val granted = ContextCompat.checkSelfPermission(
                        act,
                        Manifest.permission.READ_CALENDAR
                    ) == PackageManager.PERMISSION_GRANTED
                    if (granted) {
                        result.success(true)
                        return
                    }
                    pendingPermissionResult = result
                    ActivityCompat.requestPermissions(
                        act,
                        arrayOf(Manifest.permission.READ_CALENDAR),
                        CALENDAR_PERMISSION_REQ_CODE
                    )
                } else {
                    try {
                        val appIntent = Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS).apply {
                            data = Uri.parse("package:${ctx.packageName}")
                            flags = Intent.FLAG_ACTIVITY_NEW_TASK
                        }
                        ctx.startActivity(appIntent)
                        result.success(true)
                    } catch (e: Exception) {
                        result.error("INTENT_ERROR", e.message, null)
                    }
                }
            }

            "getDeviceCalendarEvents" -> {
                try {
                    val granted = ContextCompat.checkSelfPermission(
                        ctx,
                        Manifest.permission.READ_CALENDAR
                    ) == PackageManager.PERMISSION_GRANTED
                    if (!granted) {
                        result.success(emptyList<Map<String, Any?>>())
                        return
                    }

                    val now = System.currentTimeMillis()
                    val startFilter = call.argument<Long>("startTime") ?: now
                    val endFilter = call.argument<Long>("endTime") ?: (now + 7 * 24 * 60 * 60 * 1000L)

                    val projection = arrayOf(
                        CalendarContract.Events._ID,
                        CalendarContract.Events.TITLE,
                        CalendarContract.Events.DTSTART,
                        CalendarContract.Events.DTEND,
                        CalendarContract.Events.EVENT_LOCATION,
                        CalendarContract.Events.ALL_DAY,
                        CalendarContract.Events.AVAILABILITY
                    )

                    val selection = "(${CalendarContract.Events.DTSTART} >= ?) AND (${CalendarContract.Events.DTSTART} <= ?) AND (${CalendarContract.Events.DELETED} = 0)"
                    val selectionArgs = arrayOf(startFilter.toString(), endFilter.toString())
                    val sortOrder = "${CalendarContract.Events.DTSTART} ASC"

                    val cursor = ctx.contentResolver.query(
                        CalendarContract.Events.CONTENT_URI,
                        projection,
                        selection,
                        selectionArgs,
                        sortOrder
                    )

                    val events = mutableListOf<Map<String, Any?>>()
                    cursor?.use { c ->
                        val idIdx = c.getColumnIndex(CalendarContract.Events._ID)
                        val titleIdx = c.getColumnIndex(CalendarContract.Events.TITLE)
                        val startIdx = c.getColumnIndex(CalendarContract.Events.DTSTART)
                        val endIdx = c.getColumnIndex(CalendarContract.Events.DTEND)
                        val locIdx = c.getColumnIndex(CalendarContract.Events.EVENT_LOCATION)
                        val allDayIdx = c.getColumnIndex(CalendarContract.Events.ALL_DAY)
                        val availIdx = c.getColumnIndex(CalendarContract.Events.AVAILABILITY)

                        while (c.moveToNext()) {
                            val id = if (idIdx >= 0) c.getLong(idIdx) else 0L
                            val title = if (titleIdx >= 0) c.getString(titleIdx) ?: "Event" else "Event"
                            val dtStart = if (startIdx >= 0) c.getLong(startIdx) else 0L
                            val dtEnd = if (endIdx >= 0) c.getLong(endIdx) else dtStart + 3600000L
                            val loc = if (locIdx >= 0) c.getString(locIdx) ?: "" else ""
                            val allDay = if (allDayIdx >= 0) c.getInt(allDayIdx) == 1 else false
                            val avail = if (availIdx >= 0) c.getInt(availIdx) else CalendarContract.Events.AVAILABILITY_BUSY

                            events.add(mapOf(
                                "id" to id.toString(),
                                "title" to title,
                                "startTime" to dtStart,
                                "endTime" to dtEnd,
                                "location" to loc,
                                "isAllDay" to allDay,
                                "isBusy" to (avail == CalendarContract.Events.AVAILABILITY_BUSY)
                            ))
                        }
                    }

                    result.success(events)
                } catch (e: Exception) {
                    result.error("CALENDAR_ERROR", e.message, null)
                }
            }

            "isPhoneStatePermissionGranted" -> {
                val stateGranted = ContextCompat.checkSelfPermission(
                    ctx,
                    Manifest.permission.READ_PHONE_STATE
                ) == PackageManager.PERMISSION_GRANTED
                val logGranted = ContextCompat.checkSelfPermission(
                    ctx,
                    Manifest.permission.READ_CALL_LOG
                ) == PackageManager.PERMISSION_GRANTED
                result.success(stateGranted || logGranted)
            }

            "requestPhoneStatePermission" -> {
                val act = activity
                if (act != null) {
                    val stateGranted = ContextCompat.checkSelfPermission(
                        act,
                        Manifest.permission.READ_PHONE_STATE
                    ) == PackageManager.PERMISSION_GRANTED
                    if (stateGranted) {
                        result.success(true)
                        return
                    }
                    pendingPermissionResult = result
                    ActivityCompat.requestPermissions(
                        act,
                        arrayOf(
                            Manifest.permission.READ_PHONE_STATE,
                            Manifest.permission.READ_CALL_LOG
                        ),
                        PHONE_PERMISSION_REQ_CODE
                    )
                } else {
                    try {
                        val appIntent = Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS).apply {
                            data = Uri.parse("package:${ctx.packageName}")
                            flags = Intent.FLAG_ACTIVITY_NEW_TASK
                        }
                        ctx.startActivity(appIntent)
                        result.success(true)
                    } catch (e: Exception) {
                        result.error("INTENT_ERROR", e.message, null)
                    }
                }
            }

            else -> {
                result.notImplemented()
            }
        }
    }
}
