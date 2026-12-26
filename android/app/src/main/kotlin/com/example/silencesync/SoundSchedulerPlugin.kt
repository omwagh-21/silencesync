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
import android.os.Handler
import android.os.Looper
import android.os.PowerManager
import android.os.SystemClock
import android.provider.CalendarContract
import android.provider.ContactsContract
import android.provider.Settings
import android.util.Log
import java.util.concurrent.ExecutorService
import java.util.concurrent.Executors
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

class SoundSchedulerPlugin : FlutterPlugin, MethodChannel.MethodCallHandler, ActivityAware, PluginRegistry.RequestPermissionsResultListener, PluginRegistry.ActivityResultListener {
    companion object {
        const val CHANNEL_NAME = "com.example.silencesync/sound_scheduler"
        const val LOCATION_PERMISSION_REQ_CODE = 2001
        const val CALENDAR_PERMISSION_REQ_CODE = 2002
        const val PHONE_PERMISSION_REQ_CODE = 2003
        const val CONTACTS_PERMISSION_REQ_CODE = 2004
        const val CONTACT_PICKER_REQ_CODE = 2005
        const val SMS_PERMISSION_REQ_CODE = 2006

        private var activeChannel: MethodChannel? = null

        fun notifyFlipState(isFlipped: Boolean) {
            Looper.getMainLooper()?.let {
                Handler(it).post {
                    activeChannel?.invokeMethod("onFlipStateChanged", mapOf("isFlipped" to isFlipped))
                }
            }
        }
    }

    private var context: Context? = null
    private var activity: Activity? = null
    private var activityBinding: ActivityPluginBinding? = null
    private var pendingPermissionResult: MethodChannel.Result? = null
    private var pendingPickerResult: MethodChannel.Result? = null
    private var channel: MethodChannel? = null
    private var locationListener: LocationListener? = null
    private var isMonitoringLocations = false
    private val activeSingleShotListeners = mutableListOf<LocationListener>()
    private var singleShotTimeoutRunnable: Runnable? = null
    private val mainHandler = Handler(Looper.getMainLooper())
    private var backgroundExecutor: ExecutorService? = null
    @Volatile
    private var isEngineAttached = false

    private fun getExecutor(): ExecutorService {
        val existing = backgroundExecutor
        if (existing != null && !existing.isShutdown) return existing
        return Executors.newSingleThreadExecutor().also { backgroundExecutor = it }
    }

    private fun cancelSingleShotLocationRequests(lm: LocationManager?) {
        singleShotTimeoutRunnable?.let { mainHandler.removeCallbacks(it) }
        singleShotTimeoutRunnable = null
        if (activeSingleShotListeners.isNotEmpty()) {
            for (listener in activeSingleShotListeners) {
                try { lm?.removeUpdates(listener) } catch (_: Exception) {}
            }
            activeSingleShotListeners.clear()
        }
    }

    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        context = binding.applicationContext
        channel = MethodChannel(binding.binaryMessenger, CHANNEL_NAME)
        channel?.setMethodCallHandler(this)
        activeChannel = channel
        isEngineAttached = true
        getExecutor()
    }

    override fun onAttachedToActivity(binding: ActivityPluginBinding) {
        activity = binding.activity
        activityBinding = binding
        binding.addRequestPermissionsResultListener(this)
        binding.addActivityResultListener(this)
    }

    override fun onDetachedFromActivityForConfigChanges() {
        activityBinding?.removeRequestPermissionsResultListener(this)
        activityBinding?.removeActivityResultListener(this)
        activityBinding = null
        activity = null
    }

    override fun onReattachedToActivityForConfigChanges(binding: ActivityPluginBinding) {
        activity = binding.activity
        activityBinding = binding
        binding.addRequestPermissionsResultListener(this)
        binding.addActivityResultListener(this)
    }

    override fun onDetachedFromActivity() {
        activityBinding?.removeRequestPermissionsResultListener(this)
        activityBinding?.removeActivityResultListener(this)
        activityBinding = null
        activity = null
        pendingPermissionResult?.success(false)
        pendingPermissionResult = null
        pendingPickerResult?.success(null)
        pendingPickerResult = null
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?): Boolean {
        if (requestCode == CONTACT_PICKER_REQ_CODE) {
            val res = pendingPickerResult
            pendingPickerResult = null
            if (resultCode == Activity.RESULT_OK && data?.data != null) {
                val uri = data.data!!
                val ctx = context
                var name = ""
                var number = ""
                try {
                    ctx?.contentResolver?.query(uri, arrayOf(
                        ContactsContract.CommonDataKinds.Phone.DISPLAY_NAME,
                        ContactsContract.CommonDataKinds.Phone.NUMBER
                    ), null, null, null)?.use { cursor ->
                        if (cursor.moveToFirst()) {
                            val nameIdx = cursor.getColumnIndex(ContactsContract.CommonDataKinds.Phone.DISPLAY_NAME)
                            val numIdx = cursor.getColumnIndex(ContactsContract.CommonDataKinds.Phone.NUMBER)
                            if (nameIdx >= 0) name = cursor.getString(nameIdx) ?: ""
                            if (numIdx >= 0) number = cursor.getString(numIdx) ?: ""
                        }
                    }
                } catch (e: Exception) {
                    Log.e("SoundSchedulerPlugin", "Error picking contact: ${e.message}")
                }
                res?.success(mapOf("name" to name, "phoneNumber" to number))
            } else {
                res?.success(null)
            }
            return true
        }
        return false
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
            val stateGranted = if (ctx != null) ContextCompat.checkSelfPermission(ctx, Manifest.permission.READ_PHONE_STATE) == PackageManager.PERMISSION_GRANTED else false
            val logGranted = if (ctx != null) ContextCompat.checkSelfPermission(ctx, Manifest.permission.READ_CALL_LOG) == PackageManager.PERMISSION_GRANTED else false
            pendingPermissionResult?.success(stateGranted && logGranted)
            pendingPermissionResult = null
            return true
        } else if (requestCode == SMS_PERMISSION_REQ_CODE) {
            val ctx = context
            val smsGranted = if (ctx != null) ContextCompat.checkSelfPermission(ctx, Manifest.permission.RECEIVE_SMS) == PackageManager.PERMISSION_GRANTED else false
            pendingPermissionResult?.success(smsGranted)
            pendingPermissionResult = null
            return true
        } else if (requestCode == CONTACTS_PERMISSION_REQ_CODE) {
            val ctx = context
            val granted = if (ctx != null) ContextCompat.checkSelfPermission(ctx, Manifest.permission.READ_CONTACTS) == PackageManager.PERMISSION_GRANTED else false
            val resultGranted = granted || (grantResults.isNotEmpty() && grantResults.any { it == PackageManager.PERMISSION_GRANTED })
            pendingPermissionResult?.success(resultGranted)
            pendingPermissionResult = null
            return true
        }
        return false
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        isEngineAttached = false
        val lm = context?.getSystemService(Context.LOCATION_SERVICE) as? LocationManager
        locationListener?.let { lm?.removeUpdates(it) }
        locationListener = null
        isMonitoringLocations = false
        cancelSingleShotLocationRequests(lm)
        if (activeChannel === channel) {
            activeChannel = null
        }
        channel?.setMethodCallHandler(null)
        channel = null
        context = null
        backgroundExecutor?.shutdownNow()
        backgroundExecutor = null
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

            "isContactsPermissionGranted" -> {
                val granted = ContextCompat.checkSelfPermission(ctx, Manifest.permission.READ_CONTACTS) == PackageManager.PERMISSION_GRANTED
                result.success(granted)
            }

            "requestContactsPermission" -> {
                val act = activity
                if (act != null) {
                    pendingPermissionResult = result
                    ActivityCompat.requestPermissions(act, arrayOf(Manifest.permission.READ_CONTACTS), CONTACTS_PERMISSION_REQ_CODE)
                } else {
                    result.success(false)
                }
            }

            "pickContactFromDevice" -> {
                val act = activity
                if (act != null) {
                    pendingPickerResult = result
                    val pickIntent = Intent(Intent.ACTION_PICK, ContactsContract.CommonDataKinds.Phone.CONTENT_URI)
                    act.startActivityForResult(pickIntent, CONTACT_PICKER_REQ_CODE)
                } else {
                    result.error("NO_ACTIVITY", "Cannot open contact picker without an active activity", null)
                }
            }

            "setFlipToSilenceEnabled" -> {
                val enabled = call.argument<Boolean>("enabled") ?: true
                val mode = call.argument<String>("mode") ?: "SILENT"
                val prefs = ctx.getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
                prefs.edit()
                    .putBoolean(FlipToSilenceManager.PREFS_FLIP_ENABLED, enabled)
                    .putString(FlipToSilenceManager.PREFS_FLIP_MODE, mode)
                    .apply()

                if (enabled) {
                    FlipToSilenceManager.getInstance().startListening(ctx)
                } else {
                    FlipToSilenceManager.getInstance().stopListening()
                }
                result.success(true)
            }

            "checkAndApplyScheduleNow" -> {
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
                val appCtx = ctx.applicationContext
                getExecutor().execute {
                    AlarmHelper.saveSchedules(appCtx, schedulesJson)
                    val shouldStartService =
                        AlarmHelper.isBackgroundServiceEnabled(appCtx) && !SilenceSyncForegroundService.isRunning
                    mainHandler.post {
                        if (shouldStartService) {
                            SilenceSyncForegroundService.startService(appCtx)
                        }
                        if (isEngineAttached) {
                            result.success(true)
                        }
                    }
                }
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
                    val providers = listOfNotNull(
                        if (locationManager?.isProviderEnabled(LocationManager.GPS_PROVIDER) == true) LocationManager.GPS_PROVIDER else null,
                        if (locationManager?.isProviderEnabled(LocationManager.NETWORK_PROVIDER) == true) LocationManager.NETWORK_PROVIDER else null,
                        if (locationManager?.isProviderEnabled(LocationManager.PASSIVE_PROVIDER) == true) LocationManager.PASSIVE_PROVIDER else null
                    )

                    for (provider in providers) {
                        val l = try { locationManager?.getLastKnownLocation(provider) } catch (_: SecurityException) { null } ?: continue
                        if (bestLocation == null || l.accuracy < bestLocation.accuracy) {
                            bestLocation = l
                        }
                    }

                    val nowElapsedNanos = SystemClock.elapsedRealtimeNanos()
                    val bestAgeMs = bestLocation?.let {
                        (nowElapsedNanos - it.elapsedRealtimeNanos) / 1_000_000L
                    } ?: Long.MAX_VALUE
                    val needsActiveRefresh = bestLocation == null || bestAgeMs > 30_000L || bestLocation.accuracy > 50f

                    // Avoid stacking overlapping high-frequency single-shot GPS listeners
                    if (needsActiveRefresh && activeSingleShotListeners.isEmpty() && locationManager != null) {
                        val activeProviders = listOfNotNull(
                            if (locationManager.isProviderEnabled(LocationManager.GPS_PROVIDER)) LocationManager.GPS_PROVIDER else null,
                            if (locationManager.isProviderEnabled(LocationManager.NETWORK_PROVIDER)) LocationManager.NETWORK_PROVIDER else null
                        )
                        if (activeProviders.isNotEmpty()) {
                            val singleListener = object : LocationListener {
                                override fun onLocationChanged(loc: Location) {
                                    cancelSingleShotLocationRequests(locationManager)
                                    if (isEngineAttached) {
                                        channel?.invokeMethod("onLocationChanged", mapOf(
                                            "latitude" to loc.latitude,
                                            "longitude" to loc.longitude,
                                            "accuracy" to loc.accuracy.toDouble(),
                                            "provider" to (loc.provider ?: "gps")
                                        ))
                                    }
                                }
                                @Deprecated("Deprecated in Java")
                                override fun onStatusChanged(pr: String?, s: Int, b: Bundle?) {}
                                override fun onProviderEnabled(pr: String) {}
                                override fun onProviderDisabled(pr: String) {}
                            }
                            activeSingleShotListeners.add(singleListener)
                            for (p in activeProviders) {
                                try {
                                    locationManager.requestLocationUpdates(p, 1000L, 5f, singleListener, Looper.getMainLooper())
                                } catch (_: SecurityException) {}
                            }
                            val timeout = Runnable {
                                cancelSingleShotLocationRequests(locationManager)
                            }
                            singleShotTimeoutRunnable = timeout
                            mainHandler.postDelayed(timeout, 5000L)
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

                    if (isMonitoringLocations && locationListener != null) {
                        result.success(true)
                        return
                    }

                    locationListener?.let { locationManager?.removeUpdates(it) }
                    val listener = object : LocationListener {
                        override fun onLocationChanged(location: Location) {
                            if (isEngineAttached) {
                                channel?.invokeMethod("onLocationChanged", mapOf(
                                    "latitude" to location.latitude,
                                    "longitude" to location.longitude,
                                    "accuracy" to location.accuracy.toDouble(),
                                    "provider" to (location.provider ?: "gps")
                                ))
                            }
                        }
                        @Deprecated("Deprecated in Java")
                        override fun onStatusChanged(p: String?, s: Int, e: Bundle?) {}
                        override fun onProviderEnabled(p: String) {}
                        override fun onProviderDisabled(p: String) {}
                    }
                    locationListener = listener

                    var registered = false
                    // 1. High precision satellite GPS (15s / 15m balances accuracy and CPU/battery)
                    if (locationManager?.isProviderEnabled(LocationManager.GPS_PROVIDER) == true) {
                        try {
                            locationManager.requestLocationUpdates(
                                LocationManager.GPS_PROVIDER,
                                15000L,
                                15f,
                                listener,
                                Looper.getMainLooper()
                            )
                            registered = true
                        } catch (_: SecurityException) {}
                    }

                    // 2. Wi-Fi / Cell tower triangulation for rapid indoor fixes
                    if (locationManager?.isProviderEnabled(LocationManager.NETWORK_PROVIDER) == true) {
                        try {
                            locationManager.requestLocationUpdates(
                                LocationManager.NETWORK_PROVIDER,
                                15000L,
                                15f,
                                listener,
                                Looper.getMainLooper()
                            )
                            registered = true
                        } catch (_: SecurityException) {}
                    }

                    isMonitoringLocations = registered
                    result.success(registered)
                } catch (e: Exception) {
                    result.error("LOCATION_ERROR", e.message, null)
                }
            }

            "stopLocationMonitoring" -> {
                val locationManager = ctx.getSystemService(Context.LOCATION_SERVICE) as? LocationManager
                locationListener?.let { locationManager?.removeUpdates(it) }
                locationListener = null
                isMonitoringLocations = false
                cancelSingleShotLocationRequests(locationManager)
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
                val appCtx = ctx.applicationContext

                getExecutor().execute {
                    try {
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

                        val cursor = appCtx.contentResolver.query(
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

                        mainHandler.post {
                            if (isEngineAttached) {
                                result.success(events)
                            }
                        }
                    } catch (e: Exception) {
                        mainHandler.post {
                            if (isEngineAttached) {
                                result.error("CALENDAR_ERROR", e.message, null)
                            }
                        }
                    }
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
                // Both are required on Android 9+ so EXTRA_INCOMING_NUMBER is delivered.
                result.success(stateGranted && logGranted)
            }

            "requestPhoneStatePermission" -> {
                val act = activity
                if (act != null) {
                    val stateGranted = ContextCompat.checkSelfPermission(
                        act,
                        Manifest.permission.READ_PHONE_STATE
                    ) == PackageManager.PERMISSION_GRANTED
                    val logGranted = ContextCompat.checkSelfPermission(
                        act,
                        Manifest.permission.READ_CALL_LOG
                    ) == PackageManager.PERMISSION_GRANTED
                    if (stateGranted && logGranted) {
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

            "isSmsPermissionGranted" -> {
                val granted = ContextCompat.checkSelfPermission(
                    ctx,
                    Manifest.permission.RECEIVE_SMS
                ) == PackageManager.PERMISSION_GRANTED
                result.success(granted)
            }

            "requestSmsPermission" -> {
                val act = activity
                if (act != null) {
                    val granted = ContextCompat.checkSelfPermission(
                        act,
                        Manifest.permission.RECEIVE_SMS
                    ) == PackageManager.PERMISSION_GRANTED
                    if (granted) {
                        result.success(true)
                        return
                    }
                    pendingPermissionResult = result
                    ActivityCompat.requestPermissions(
                        act,
                        arrayOf(Manifest.permission.RECEIVE_SMS),
                        SMS_PERMISSION_REQ_CODE
                    )
                } else {
                    result.success(false)
                }
            }

            else -> {
                result.notImplemented()
            }
        }
    }
}
