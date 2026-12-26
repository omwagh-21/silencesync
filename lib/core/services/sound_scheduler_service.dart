import 'dart:convert';
import 'dart:io' show Platform;
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import '../../features/time_rules/domain/models/time_schedule.dart';

class NativeScheduleState {
  final bool isActive;
  final String? activeId;
  final String? activeTitle;
  final String ringerMode;
  final bool hasDndAccess;

  const NativeScheduleState({
    required this.isActive,
    this.activeId,
    this.activeTitle,
    required this.ringerMode,
    required this.hasDndAccess,
  });

  factory NativeScheduleState.fallback() {
    return const NativeScheduleState(
      isActive: false,
      activeId: null,
      activeTitle: null,
      ringerMode: 'NORMAL',
      hasDndAccess: true,
    );
  }
}

class BackgroundReliabilityStatus {
  final bool hasDndAccess;
  final bool isBatteryOptimizationIgnored;
  final bool canScheduleExactAlarms;
  final bool hasNotificationPermission;
  final bool hasLocationPermission;
  final bool isBackgroundServiceRunning;
  final bool isBackgroundServiceEnabled;

  const BackgroundReliabilityStatus({
    required this.hasDndAccess,
    required this.isBatteryOptimizationIgnored,
    required this.canScheduleExactAlarms,
    required this.hasNotificationPermission,
    this.hasLocationPermission = true,
    required this.isBackgroundServiceRunning,
    required this.isBackgroundServiceEnabled,
  });

  bool get isFullyConfigured =>
      hasDndAccess &&
      isBatteryOptimizationIgnored &&
      canScheduleExactAlarms &&
      hasNotificationPermission &&
      hasLocationPermission;

  int get missingPermissionsCount {
    int count = 0;
    if (!hasDndAccess) count++;
    if (!isBatteryOptimizationIgnored) count++;
    if (!canScheduleExactAlarms) count++;
    if (!hasNotificationPermission) count++;
    if (!hasLocationPermission) count++;
    return count;
  }

  factory BackgroundReliabilityStatus.fallback() {
    return const BackgroundReliabilityStatus(
      hasDndAccess: true,
      isBatteryOptimizationIgnored: true,
      canScheduleExactAlarms: true,
      hasNotificationPermission: true,
      hasLocationPermission: true,
      isBackgroundServiceRunning: true,
      isBackgroundServiceEnabled: true,
    );
  }
}

class SoundSchedulerService {
  static const MethodChannel _channel = MethodChannel('com.example.silencesync/sound_scheduler');
  static SoundSchedulerService? _instance;
  factory SoundSchedulerService() => _instance ??= SoundSchedulerService._internal();

  void Function(double lat, double lon, double acc)? onLocationUpdate;
  void Function(bool isFlipped)? onFlipStateChanged;

  SoundSchedulerService._internal() {
    _channel.setMethodCallHandler(_handleMethodCall);
  }

  Future<dynamic> _handleMethodCall(MethodCall call) async {
    if (call.method == 'onLocationChanged') {
      final args = call.arguments;
      if (args is Map) {
        final lat = (args['latitude'] as num?)?.toDouble();
        final lon = (args['longitude'] as num?)?.toDouble();
        final acc = (args['accuracy'] as num?)?.toDouble() ?? 10.0;
        if (lat != null && lon != null) {
          onLocationUpdate?.call(lat, lon, acc);
        }
      }
    } else if (call.method == 'onFlipStateChanged') {
      final args = call.arguments;
      if (args is Map) {
        final isFlipped = args['isFlipped'] as bool? ?? false;
        onFlipStateChanged?.call(isFlipped);
      }
    }
    return null;
  }

  bool get _isAndroid {
    if (kIsWeb) return false;
    return Platform.isAndroid;
  }

  Future<bool> isDndAccessGranted() async {
    if (!_isAndroid) return true;
    try {
      final bool? result = await _channel.invokeMethod<bool>('isDndAccessGranted');
      return result ?? false;
    } on PlatformException catch (e) {
      debugPrint('Error checking DND access: ${e.message}');
      return false;
    }
  }

  Future<bool> requestDndAccess() async {
    if (!_isAndroid) return true;
    try {
      final bool? result = await _channel.invokeMethod<bool>('requestDndAccess');
      return result ?? false;
    } on PlatformException catch (e) {
      debugPrint('Error requesting DND access: ${e.message}');
      return false;
    }
  }

  Future<bool> canScheduleExactAlarms() async {
    if (!_isAndroid) return true;
    try {
      final bool? result = await _channel.invokeMethod<bool>('canScheduleExactAlarms');
      return result ?? true;
    } on PlatformException catch (e) {
      debugPrint('Error checking exact alarm permission: ${e.message}');
      return true;
    }
  }

  Future<bool> requestExactAlarmPermission() async {
    if (!_isAndroid) return true;
    try {
      final bool? result = await _channel.invokeMethod<bool>('requestExactAlarmPermission');
      return result ?? false;
    } on PlatformException catch (e) {
      debugPrint('Error opening exact alarm settings: ${e.message}');
      return false;
    }
  }

  Future<bool> isIgnoringBatteryOptimizations() async {
    if (!_isAndroid) return true;
    try {
      final bool? result = await _channel.invokeMethod<bool>('isIgnoringBatteryOptimizations');
      return result ?? true;
    } on PlatformException catch (e) {
      debugPrint('Error checking battery optimization: ${e.message}');
      return true;
    }
  }

  Future<bool> requestIgnoreBatteryOptimizations() async {
    if (!_isAndroid) return true;
    try {
      final bool? result = await _channel.invokeMethod<bool>('requestIgnoreBatteryOptimizations');
      return result ?? false;
    } on PlatformException catch (e) {
      debugPrint('Error requesting battery optimization exemption: ${e.message}');
      return false;
    }
  }

  Future<bool> isNotificationPermissionGranted() async {
    if (!_isAndroid) return true;
    try {
      final bool? result = await _channel.invokeMethod<bool>('isNotificationPermissionGranted');
      return result ?? true;
    } on PlatformException catch (e) {
      debugPrint('Error checking notification permission: ${e.message}');
      return true;
    }
  }

  Future<bool> requestNotificationPermission() async {
    if (!_isAndroid) return true;
    try {
      final bool? result = await _channel.invokeMethod<bool>('requestNotificationPermission');
      return result ?? false;
    } on PlatformException catch (e) {
      debugPrint('Error opening notification settings: ${e.message}');
      return false;
    }
  }

  Future<bool> isBackgroundServiceRunning() async {
    if (!_isAndroid) return false;
    try {
      final bool? result = await _channel.invokeMethod<bool>('isBackgroundServiceRunning');
      return result ?? false;
    } on PlatformException catch (e) {
      debugPrint('Error checking background service running: ${e.message}');
      return false;
    }
  }

  Future<bool> isBackgroundServiceEnabled() async {
    if (!_isAndroid) return false;
    try {
      final bool? result = await _channel.invokeMethod<bool>('isBackgroundServiceEnabled');
      return result ?? true;
    } on PlatformException catch (e) {
      debugPrint('Error checking background service enabled: ${e.message}');
      return true;
    }
  }

  Future<bool> setBackgroundServiceEnabled(bool enabled) async {
    if (!_isAndroid) return true;
    try {
      final bool? result = await _channel.invokeMethod<bool>('setBackgroundServiceEnabled', {
        'enabled': enabled,
      });
      return result ?? false;
    } on PlatformException catch (e) {
      debugPrint('Error setting background service enabled: ${e.message}');
      return false;
    }
  }

  Future<bool> openAppDetailsSettings() async {
    if (!_isAndroid) return true;
    try {
      final bool? result = await _channel.invokeMethod<bool>('openAppDetailsSettings');
      return result ?? false;
    } on PlatformException catch (e) {
      debugPrint('Error opening app details settings: ${e.message}');
      return false;
    }
  }

  Future<bool> isContactsPermissionGranted() async {
    if (!_isAndroid) return true;
    try {
      final bool? result = await _channel.invokeMethod<bool>('isContactsPermissionGranted');
      return result ?? false;
    } on PlatformException catch (e) {
      debugPrint('Error checking contacts permission: ${e.message}');
      return false;
    }
  }

  Future<bool> requestContactsPermission() async {
    if (!_isAndroid) return true;
    try {
      final bool? result = await _channel.invokeMethod<bool>('requestContactsPermission');
      return result ?? false;
    } on PlatformException catch (e) {
      debugPrint('Error requesting contacts permission: ${e.message}');
      return false;
    }
  }

  Future<Map<String, String>?> pickContactFromDevice() async {
    if (!_isAndroid) return null;
    try {
      final dynamic result = await _channel.invokeMethod('pickContactFromDevice');
      if (result is Map) {
        return {
          'name': result['name']?.toString() ?? '',
          'phoneNumber': result['phoneNumber']?.toString() ?? '',
        };
      }
      return null;
    } on PlatformException catch (e) {
      debugPrint('Error picking contact: ${e.message}');
      return null;
    }
  }

  Future<List<Map<String, String>>> getDeviceContacts() async {
    if (!_isAndroid) return [];
    try {
      final dynamic result = await _channel.invokeMethod('getDeviceContacts');
      if (result is List) {
        return result.whereType<Map>().map((m) => {
          'name': m['name']?.toString() ?? '',
          'phoneNumber': m['phoneNumber']?.toString() ?? '',
        }).toList();
      }
      return [];
    } on PlatformException catch (e) {
      debugPrint('Error reading device contacts: ${e.message}');
      return [];
    }
  }

  Future<bool> setFlipToSilenceEnabled(bool enabled, {String mode = 'SILENT'}) async {
    if (!_isAndroid) return true;
    try {
      final bool? result = await _channel.invokeMethod<bool>('setFlipToSilenceEnabled', {
        'enabled': enabled,
        'mode': mode,
      });
      return result ?? false;
    } on PlatformException catch (e) {
      debugPrint('Error setting flip to silence: ${e.message}');
      return false;
    }
  }

  Future<bool> checkAndApplyScheduleNow() async {
    if (!_isAndroid) return true;
    try {
      final bool? result = await _channel.invokeMethod<bool>('checkAndApplyScheduleNow');
      return result ?? false;
    } on PlatformException catch (e) {
      debugPrint('Error running manual schedule sync check: ${e.message}');
      return false;
    }
  }

  Future<BackgroundReliabilityStatus> getBackgroundReliabilityStatus() async {
    if (!_isAndroid) return BackgroundReliabilityStatus.fallback();
    try {
      final dynamic raw = await _channel.invokeMethod('getBackgroundReliabilityStatus');
      if (raw is Map) {
        return BackgroundReliabilityStatus(
          hasDndAccess: raw['hasDndAccess'] == true,
          isBatteryOptimizationIgnored: raw['isBatteryOptimizationIgnored'] == true,
          canScheduleExactAlarms: raw['canScheduleExactAlarms'] == true,
          hasNotificationPermission: raw['hasNotificationPermission'] == true,
          hasLocationPermission: raw['hasLocationPermission'] == true,
          isBackgroundServiceRunning: raw['isBackgroundServiceRunning'] == true,
          isBackgroundServiceEnabled: raw['isBackgroundServiceEnabled'] == true,
        );
      }
      return BackgroundReliabilityStatus.fallback();
    } on PlatformException catch (e) {
      debugPrint('Error getting background reliability status: ${e.message}');
      return BackgroundReliabilityStatus.fallback();
    }
  }

  Future<String> getCurrentRingerMode() async {
    if (!_isAndroid) return 'NORMAL';
    try {
      final String? result = await _channel.invokeMethod<String>('getCurrentRingerMode');
      return result ?? 'NORMAL';
    } on PlatformException catch (e) {
      debugPrint('Error getting ringer mode: ${e.message}');
      return 'NORMAL';
    }
  }

  Future<bool> setRingerMode(SilenceMode mode) async {
    if (!_isAndroid) return true;
    try {
      final bool? result = await _channel.invokeMethod<bool>('setRingerMode', {'mode': mode.code});
      return result ?? false;
    } on PlatformException catch (e) {
      debugPrint('Error setting ringer mode: ${e.message}');
      return false;
    }
  }

  Future<bool> restoreSound() async {
    if (!_isAndroid) return true;
    try {
      final bool? result = await _channel.invokeMethod<bool>('restoreSound');
      return result ?? false;
    } on PlatformException catch (e) {
      debugPrint('Error restoring sound: ${e.message}');
      return false;
    }
  }

  Future<bool> syncSchedules(List<TimeSchedule> schedules) async {
    if (!_isAndroid) return true;
    try {
      final schedulesJson = jsonEncode(schedules.map((s) => s.toJson()).toList());
      final bool? result = await _channel.invokeMethod<bool>('syncSchedules', {
        'schedulesJson': schedulesJson,
      });
      return result ?? false;
    } on PlatformException catch (e) {
      debugPrint('Error syncing schedules: ${e.message}');
      return false;
    }
  }

  Future<NativeScheduleState> getActiveScheduleState() async {
    if (!_isAndroid) return NativeScheduleState.fallback();
    try {
      final dynamic raw = await _channel.invokeMethod('getActiveScheduleState');
      if (raw is Map) {
        return NativeScheduleState(
          isActive: raw['isActive'] == true,
          activeId: raw['activeId'] as String?,
          activeTitle: raw['activeTitle'] as String?,
          ringerMode: raw['ringerMode'] as String? ?? 'NORMAL',
          hasDndAccess: raw['hasDndAccess'] == true,
        );
      }
      return NativeScheduleState.fallback();
    } on PlatformException catch (e) {
      debugPrint('Error getting active schedule state: ${e.message}');
      return NativeScheduleState.fallback();
    }
  }

  Future<bool> isLocationPermissionGranted() async {
    if (!_isAndroid) return true;
    try {
      final bool? result = await _channel.invokeMethod<bool>('isLocationPermissionGranted');
      return result ?? false;
    } on PlatformException catch (e) {
      debugPrint('Error checking location permission: ${e.message}');
      return false;
    }
  }

  Future<bool> requestLocationPermission() async {
    if (!_isAndroid) return true;
    try {
      final bool? result = await _channel.invokeMethod<bool>('requestLocationPermission');
      return result ?? false;
    } on PlatformException catch (e) {
      debugPrint('Error requesting location permission: ${e.message}');
      return false;
    }
  }

  Future<bool> isLocationServiceEnabled() async {
    if (!_isAndroid) return true;
    try {
      final bool? result = await _channel.invokeMethod<bool>('isLocationServiceEnabled');
      return result ?? false;
    } on PlatformException catch (e) {
      debugPrint('Error checking location service enabled: ${e.message}');
      return false;
    }
  }

  Future<bool> openLocationSettings() async {
    if (!_isAndroid) return true;
    try {
      final bool? result = await _channel.invokeMethod<bool>('openLocationSettings');
      return result ?? false;
    } on PlatformException catch (e) {
      debugPrint('Error opening location settings: ${e.message}');
      return false;
    }
  }

  Future<Map<String, double>?> getCurrentGpsLocation() async {
    if (!_isAndroid) return null;
    try {
      final dynamic raw = await _channel.invokeMethod('getCurrentLocation');
      if (raw is Map) {
        final lat = (raw['latitude'] as num?)?.toDouble();
        final lon = (raw['longitude'] as num?)?.toDouble();
        final acc = (raw['accuracy'] as num?)?.toDouble() ?? 10.0;
        if (lat != null && lon != null) {
          return {
            'latitude': lat,
            'longitude': lon,
            'accuracy': acc,
          };
        }
      }
      return null;
    } on PlatformException catch (e) {
      debugPrint('Error getting GPS location: ${e.message}');
      return null;
    }
  }

  Future<bool> startLocationMonitoring() async {
    if (!_isAndroid) return true;
    try {
      final bool? result = await _channel.invokeMethod<bool>('startLocationMonitoring');
      return result ?? false;
    } on PlatformException catch (e) {
      debugPrint('Error starting location monitoring: ${e.message}');
      return false;
    }
  }

  Future<bool> stopLocationMonitoring() async {
    if (!_isAndroid) return true;
    try {
      final bool? result = await _channel.invokeMethod<bool>('stopLocationMonitoring');
      return result ?? false;
    } on PlatformException catch (e) {
      debugPrint('Error stopping location monitoring: ${e.message}');
      return false;
    }
  }

  Future<bool> isCalendarPermissionGranted() async {
    if (!_isAndroid) return true;
    try {
      final bool? result = await _channel.invokeMethod<bool>('isCalendarPermissionGranted');
      return result ?? false;
    } on PlatformException catch (e) {
      debugPrint('Error checking calendar permission: ${e.message}');
      return false;
    }
  }

  Future<bool> requestCalendarPermission() async {
    if (!_isAndroid) return true;
    try {
      final bool? result = await _channel.invokeMethod<bool>('requestCalendarPermission');
      return result ?? false;
    } on PlatformException catch (e) {
      debugPrint('Error requesting calendar permission: ${e.message}');
      return false;
    }
  }

  Future<List<Map<String, dynamic>>> getDeviceCalendarEvents({
    DateTime? startTime,
    DateTime? endTime,
  }) async {
    if (!_isAndroid) return [];
    try {
      final startMs = (startTime ?? DateTime.now().subtract(const Duration(days: 1))).millisecondsSinceEpoch;
      final endMs = (endTime ?? DateTime.now().add(const Duration(days: 14))).millisecondsSinceEpoch;
      final dynamic raw = await _channel.invokeMethod('getDeviceCalendarEvents', {
        'startTime': startMs,
        'endTime': endMs,
      });
      if (raw is List) {
        return raw.map((e) => Map<String, dynamic>.from(e as Map)).toList();
      }
      return [];
    } on PlatformException catch (e) {
      debugPrint('Error fetching calendar events: ${e.message}');
      return [];
    }
  }

  Future<bool> isPhoneStatePermissionGranted() async {
    if (!_isAndroid) return true;
    try {
      final bool? result = await _channel.invokeMethod<bool>('isPhoneStatePermissionGranted');
      return result ?? false;
    } on PlatformException catch (e) {
      debugPrint('Error checking phone state permission: ${e.message}');
      return false;
    }
  }

  Future<bool> requestPhoneStatePermission() async {
    if (!_isAndroid) return true;
    try {
      final bool? result = await _channel.invokeMethod<bool>('requestPhoneStatePermission');
      return result ?? false;
    } on PlatformException catch (e) {
      debugPrint('Error requesting phone state permission: ${e.message}');
      return false;
    }
  }

  Future<bool> isSmsPermissionGranted() async {
    if (!_isAndroid) return true;
    try {
      final bool? result = await _channel.invokeMethod<bool>('isSmsPermissionGranted');
      return result ?? false;
    } on PlatformException catch (e) {
      debugPrint('Error checking SMS permission: ${e.message}');
      return false;
    }
  }

  Future<bool> requestSmsPermission() async {
    if (!_isAndroid) return true;
    try {
      final bool? result = await _channel.invokeMethod<bool>('requestSmsPermission');
      return result ?? false;
    } on PlatformException catch (e) {
      debugPrint('Error requesting SMS permission: ${e.message}');
      return false;
    }
  }
}
