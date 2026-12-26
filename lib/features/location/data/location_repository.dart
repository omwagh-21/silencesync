import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/widgets.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../../../core/services/activity_service.dart';
import '../../../core/services/sound_scheduler_service.dart';
import '../../../custom_config.dart';
import '../../rules/data/rule_engine_service.dart';
import '../../rules/domain/models/active_rule.dart';
import '../../time_rules/domain/models/time_schedule.dart';

class GeofenceLocationItem {
  final String id;
  final String name;
  final String address;
  final double latitude;
  final double longitude;
  final double radiusMeters;
  final SilenceMode silenceMode;
  final bool isInside;
  final bool isEnabled;

  const GeofenceLocationItem({
    required this.id,
    required this.name,
    required this.address,
    required this.latitude,
    required this.longitude,
    required this.radiusMeters,
    this.silenceMode = SilenceMode.silent,
    this.isInside = false,
    this.isEnabled = false,
  });

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'address': address,
    'latitude': latitude,
    'longitude': longitude,
    'radiusMeters': radiusMeters,
    'silenceMode': silenceMode.name,
    'isInside': isInside,
    'isEnabled': isEnabled,
  };

  factory GeofenceLocationItem.fromJson(Map<String, dynamic> json) => GeofenceLocationItem(
    id: json['id'] as String,
    name: json['name'] as String,
    address: json['address'] as String,
    latitude: (json['latitude'] as num).toDouble(),
    longitude: (json['longitude'] as num).toDouble(),
    radiusMeters: (json['radiusMeters'] as num).toDouble(),
    silenceMode: SilenceMode.values.firstWhere(
      (m) => m.name == json['silenceMode'],
      orElse: () => SilenceMode.silent,
    ),
    isInside: json['isInside'] as bool? ?? false,
    isEnabled: json['isEnabled'] as bool? ?? false,
  );

  GeofenceLocationItem copyWith({
    String? id,
    String? name,
    String? address,
    double? latitude,
    double? longitude,
    double? radiusMeters,
    SilenceMode? silenceMode,
    bool? isInside,
    bool? isEnabled,
  }) {
    return GeofenceLocationItem(
      id: id ?? this.id,
      name: name ?? this.name,
      address: address ?? this.address,
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      radiusMeters: radiusMeters ?? this.radiusMeters,
      silenceMode: silenceMode ?? this.silenceMode,
      isInside: isInside ?? this.isInside,
      isEnabled: isEnabled ?? this.isEnabled,
    );
  }
}

class LocationRepository extends ChangeNotifier {
  static const String _prefsKey = 'silencesync_geofences';
  static const String _autoKey = 'silencesync_auto_geofence';
  static final LocationRepository _instance = LocationRepository._internal();
  factory LocationRepository() => _instance;
  LocationRepository._internal();

  final SoundSchedulerService _soundService = SoundSchedulerService();
  final ActivityService _activityService = ActivityService();

  List<GeofenceLocationItem> _locations = List<GeofenceLocationItem>.from(_defaultLocations());
  bool _isLoading = false;
  bool _hasLocationPermission = true;
  bool _isLocationServiceEnabled = true;
  bool _hasBackgroundLocation = true;
  bool _isAutoGeofenceActive = true;

  static const String _latKey = 'silencesync_last_lat';
  static const String _lonKey = 'silencesync_last_lon';

  // Real user default coordinates (India / Maharashtra: 19.8762, 75.3433) instead of America
  double _deviceLatitude = 19.8762;
  double _deviceLongitude = 75.3433;
  double _deviceAccuracy = 10.0;
  bool _hasRealGpsFix = false;
  Timer? _gpsMonitorTimer;

  List<GeofenceLocationItem> get locations => List.unmodifiable(_locations);
  bool get isLoading => _isLoading;
  bool get hasLocationPermission => _hasLocationPermission;
  bool get isLocationServiceEnabled => _isLocationServiceEnabled;
  bool get hasBackgroundLocation => _hasBackgroundLocation;
  bool get isAutoGeofenceActive => _isAutoGeofenceActive;
  double get deviceLatitude => _deviceLatitude;
  double get deviceLongitude => _deviceLongitude;
  double get deviceAccuracy => _deviceAccuracy;
  bool get hasRealGpsFix => _hasRealGpsFix;

  String get accuracyDescription {
    if (_deviceAccuracy <= 15.0) {
      return 'Pinpoint GPS (±${_deviceAccuracy.toStringAsFixed(1)}m)';
    } else if (_deviceAccuracy <= 40.0) {
      return 'Wi-Fi / Fused Fix (±${_deviceAccuracy.toStringAsFixed(0)}m)';
    } else {
      return 'Approximate Cell (±${_deviceAccuracy.toStringAsFixed(0)}m)';
    }
  }

  GeofenceLocationItem? get activeGeofence {
    try {
      return _locations.firstWhere((l) => l.isInside && l.isEnabled);
    } catch (_) {
      return null;
    }
  }

  /// Calculates real distance in meters between two GPS coordinates using Haversine formula
  static double calculateDistanceMeters(double lat1, double lon1, double lat2, double lon2) {
    const p = 0.017453292519943295; // Math.PI / 180
    final a = 0.5 - math.cos((lat2 - lat1) * p) / 2 +
        math.cos(lat1 * p) * math.cos(lat2 * p) *
        (1 - math.cos((lon2 - lon1) * p)) / 2;
    return 12742000 * math.asin(math.sqrt(a.clamp(0.0, 1.0)));
  }

  double distanceTo(GeofenceLocationItem item) {
    return calculateDistanceMeters(_deviceLatitude, _deviceLongitude, item.latitude, item.longitude);
  }

  Future<void> initialize() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final jsonStr = prefs.getString(_prefsKey);
      _isAutoGeofenceActive = prefs.getBool(_autoKey) ?? true;
      _deviceLatitude = prefs.getDouble(_latKey) ?? _deviceLatitude;
      _deviceLongitude = prefs.getDouble(_lonKey) ?? _deviceLongitude;

      if (jsonStr != null && jsonStr.isNotEmpty) {
        final List<dynamic> list = jsonDecode(jsonStr);
        final loaded = list.map((e) => GeofenceLocationItem.fromJson(e as Map<String, dynamic>)).toList();
        // Remove legacy sample geofences and ensure any sample geofences default to OFF
        _locations = loaded.map((l) {
          if (l.id.startsWith('geo_sample_')) {
            return l.copyWith(isEnabled: false);
          }
          return l;
        }).where((l) => !const {'geo_1', 'geo_2', 'geo_3'}.contains(l.id)).toList();
        notifyListeners();
        if (_locations.length != loaded.length) {
          await _persist();
        }
      } else {
        _locations = List<GeofenceLocationItem>.from(_defaultLocations());
        await _persist();
      }

      // Check real location permission & whether device GPS service is turned ON
      _hasLocationPermission = await _soundService.isLocationPermissionGranted();
      _isLocationServiceEnabled = await _soundService.isLocationServiceEnabled();

      // Listen to live GPS location stream from Android hardware GNSS and network fusion
      _soundService.onLocationUpdate = (lat, lon, acc) {
        _deviceLatitude = lat;
        _deviceLongitude = lon;
        _deviceAccuracy = acc;
        _hasRealGpsFix = true;
        _hasLocationPermission = true;
        _persistCoordinates(lat, lon);
        if (_isAutoGeofenceActive) {
          checkGeofencesAgainstCoordinates(_deviceLatitude, _deviceLongitude);
        }
        notifyListeners();
      };

      // Refresh real GPS location and verify quiet zones
      await refreshCurrentLocation();
      startAutoMonitoring();
    } catch (e) {
      debugPrint('Error loading geofences: $e');
      _locations = [];
    }
  }

  /// Queries the device's real GPS hardware receiver & fused location provider.
  /// Never overwrites genuine GPS fixes with distant ISP IP addresses.
  Future<Map<String, double>?> refreshCurrentLocation() async {
    try {
      final loc = await _soundService.getCurrentGpsLocation();
      if (loc != null && (loc['latitude'] ?? 0.0) != 0.0) {
        _deviceLatitude = loc['latitude'] ?? _deviceLatitude;
        _deviceLongitude = loc['longitude'] ?? _deviceLongitude;
        _deviceAccuracy = loc['accuracy'] ?? _deviceAccuracy;
        _hasRealGpsFix = true;
        _hasLocationPermission = true;
        await _persistCoordinates(_deviceLatitude, _deviceLongitude);

        if (_isAutoGeofenceActive) {
          await checkGeofencesAgainstCoordinates(_deviceLatitude, _deviceLongitude);
        }
        notifyListeners();
        return loc;
      }
    } catch (e) {
      debugPrint('Error refreshing live GPS coordinates: $e');
    }

    // Return the cached high-precision coordinates rather than corrupting with inaccurate ISP data
    return {
      'latitude': _deviceLatitude,
      'longitude': _deviceLongitude,
      'accuracy': _deviceAccuracy,
    };
  }

  Future<void> _persistCoordinates(double lat, double lon) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setDouble(_latKey, lat);
      await prefs.setDouble(_lonKey, lon);
    } catch (_) {}
  }

  /// 100% Free Reverse Geocoding using OpenStreetMap Nominatim and Komoot Photon
  /// Converts real GPS coordinates into exact street name, neighborhood, and city.
  Future<String?> reverseGeocodeCoordinates(double lat, double lon) async {
    // 1. Try Komoot Photon (Fast, free OpenStreetMap API)
    try {
      final photonUri = Uri.parse('https://photon.komoot.io/reverse?lat=$lat&lon=$lon');
      final res = await http.get(photonUri).timeout(const Duration(seconds: 3));
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body);
        final features = data['features'] as List?;
        if (features != null && features.isNotEmpty) {
          final props = features.first['properties'] as Map<String, dynamic>?;
          if (props != null) {
            final name = props['name'] as String?;
            final street = props['street'] as String?;
            final city = props['city'] as String? ?? props['district'] as String?;
            final country = props['country'] as String?;
            final parts = [name, street, city, country].where((p) => p != null && p.isNotEmpty).toList();
            if (parts.isNotEmpty) return parts.join(', ');
          }
        }
      }
    } catch (_) {}

    // 2. Fallback to OpenStreetMap Nominatim
    try {
      final nominatimUri = Uri.parse('https://nominatim.openstreetmap.org/reverse?lat=$lat&lon=$lon&format=json');
      final res = await http.get(
        nominatimUri,
        headers: {'User-Agent': 'SilenceSync-App/1.0 (contact@silencesync.app)'},
      ).timeout(const Duration(seconds: 3));
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body);
        final displayName = data['display_name'] as String?;
        if (displayName != null && displayName.isNotEmpty) {
          return displayName;
        }
      }
    } catch (_) {}

    return null;
  }

  /// Automatically silences device when inside a place, and restores sound when exiting
  Future<void> checkGeofencesAgainstCoordinates(double userLat, double userLon) async {
    bool stateChanged = false;

    final updated = <GeofenceLocationItem>[];
    for (final loc in _locations) {
      if (!loc.isEnabled) {
        updated.add(loc.copyWith(isInside: false));
        continue;
      }

      final dist = calculateDistanceMeters(userLat, userLon, loc.latitude, loc.longitude);
      final isInsideNow = dist <= loc.radiusMeters;

      if (isInsideNow) {
        if (!loc.isInside) {
          stateChanged = true;
          await RuleEngineService().registerRule(
            ActiveRule(
              id: loc.id,
              title: loc.name,
              source: RuleSource.geofence,
              requestedMode: loc.silenceMode,
              priority: RuleSource.geofence.defaultPriority,
              activatedAt: DateTime.now(),
              details: '${dist.toInt()}m from center · ${loc.silenceMode.label} mode',
            ),
          );
          await _activityService.logActivity(
            title: CustomConfig.formatMessage(
              CustomConfig.notifLocationEnteredTitle,
              {'name': loc.name},
            ),
            subtitle: CustomConfig.formatMessage(
              CustomConfig.notifLocationEnteredBody,
              {
                'name': loc.name,
                'distance': dist.toInt().toString(),
                'mode': loc.silenceMode.label,
              },
            ),
            type: ActivityType.location,
            statusLabel: loc.silenceMode.label.toUpperCase(),
          );
        }
      } else if (loc.isInside) {
        stateChanged = true;
        await RuleEngineService().removeRule(loc.id);
        await _activityService.logActivity(
          title: CustomConfig.formatMessage(
            CustomConfig.notifLocationExitedTitle,
            {'name': loc.name},
          ),
          subtitle: CustomConfig.formatMessage(
            CustomConfig.notifLocationExitedBody,
            {
              'name': loc.name,
              'distance': dist.toInt().toString(),
            },
          ),
          type: ActivityType.location,
          statusLabel: 'NORMAL',
        );
      }

      updated.add(loc.copyWith(isInside: isInsideNow));
    }

    if (stateChanged) {
      _locations = updated;
      await _persist();
      notifyListeners();
    }
  }

  bool get isAutoSilencingActive => _isAutoGeofenceActive;

  void setAutoGeofenceActive(bool active) async {
    _isAutoGeofenceActive = active;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_autoKey, active);
    } catch (_) {}

    if (active) {
      await refreshCurrentLocation();
    }
  }

  void startAutoMonitoring() {
    _gpsMonitorTimer?.cancel();
    final isTest = WidgetsBinding.instance.runtimeType.toString().toLowerCase().contains('test');
    if (!isTest) {
      _soundService.startLocationMonitoring();
      // Periodically refresh GPS location every 20 seconds
      _gpsMonitorTimer = Timer.periodic(const Duration(seconds: 20), (_) {
        refreshCurrentLocation();
      });
    }
  }

  void stopAutoMonitoring() {
    _gpsMonitorTimer?.cancel();
    _gpsMonitorTimer = null;
    _soundService.stopLocationMonitoring();
  }

  Future<void> checkPermissionsAndServices() async {
    _hasLocationPermission = await _soundService.isLocationPermissionGranted();
    _isLocationServiceEnabled = await _soundService.isLocationServiceEnabled();
    notifyListeners();
  }

  Future<void> requestDeviceLocationPermission() async {
    await _soundService.requestLocationPermission();
    _hasLocationPermission = await _soundService.isLocationPermissionGranted();
    _isLocationServiceEnabled = await _soundService.isLocationServiceEnabled();
    notifyListeners();
  }

  Future<void> openLocationSettings() async {
    await _soundService.openLocationSettings();
    _hasLocationPermission = await _soundService.isLocationPermissionGranted();
    _isLocationServiceEnabled = await _soundService.isLocationServiceEnabled();
    notifyListeners();
  }

  static List<GeofenceLocationItem> _defaultLocations() => [];

  Future<void> _persist() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final jsonStr = jsonEncode(_locations.map((e) => e.toJson()).toList());
      await prefs.setString(_prefsKey, jsonStr);
    } catch (e) {
      debugPrint('Error saving geofences: $e');
    }
  }

  Future<void> addLocation(GeofenceLocationItem item) async {
    _locations = List<GeofenceLocationItem>.from(_locations);
    _locations.insert(0, item);
    notifyListeners();
    await _persist();
    await _activityService.logActivity(
      title: 'Geofence Zone Added',
      subtitle: '${item.name} (${item.radiusMeters.toInt()}m radius)',
      type: ActivityType.location,
      statusLabel: 'SAVED',
    );
  }

  Future<void> updateLocation(GeofenceLocationItem item) async {
    final idx = _locations.indexWhere((l) => l.id == item.id);
    if (idx != -1) {
      _locations[idx] = item;
      notifyListeners();
      await _persist();
    }
  }

  Future<void> deleteLocation(String id) async {
    final item = _locations.firstWhere((l) => l.id == id, orElse: () => _locations.first);
    final wasInside = item.isInside;
    final name = item.name;
    _locations.removeWhere((l) => l.id == id);
    notifyListeners();
    await _persist();

    await _activityService.logActivity(
      title: 'Geofence Removed: $name',
      subtitle: 'Quiet zone perimeter removed.',
      type: ActivityType.location,
      statusLabel: 'DELETED',
    );

    if (wasInside) {
      await _soundService.restoreSound();
    }
  }

  Future<void> toggleLocation(String id, bool enabled) async {
    final idx = _locations.indexWhere((l) => l.id == id);
    if (idx != -1) {
      final current = _locations[idx];
      _locations[idx] = current.copyWith(isEnabled: enabled);
      notifyListeners();
      await _persist();

      await _activityService.logActivity(
        title: '${enabled ? "Enabled" : "Paused"} Zone: ${current.name}',
        subtitle: enabled ? 'Geofence quiet zone is active.' : 'Quiet zone monitoring paused.',
        type: ActivityType.location,
        statusLabel: enabled ? 'ENABLED' : 'PAUSED',
      );

      if (!enabled && current.isInside) {
        await _soundService.restoreSound();
      }
    }
  }

  /// Simulates entering or exiting a geofence zone and applies sound mode
  Future<void> toggleZoneSimulation(String id) async {
    final idx = _locations.indexWhere((l) => l.id == id);
    if (idx == -1) return;

    final loc = _locations[idx];
    final entering = !loc.isInside;

    _locations = _locations.map((l) {
      if (l.id == id) {
        return l.copyWith(isInside: entering);
      }
      return l;
    }).toList();

    notifyListeners();
    await _persist();

    if (entering && loc.isEnabled) {
      await _soundService.setRingerMode(loc.silenceMode);
      await _activityService.logActivity(
        title: 'Entered ${loc.name}',
        subtitle: 'GPS geofence triggered. Phone silenced (${loc.silenceMode.label} mode).',
        type: ActivityType.location,
        statusLabel: loc.silenceMode.label.toUpperCase(),
      );
    } else {
      await _soundService.restoreSound();
      await _activityService.logActivity(
        title: 'Exited ${loc.name}',
        subtitle: 'Left geofence perimeter. Ringer restored to Normal.',
        type: ActivityType.location,
        statusLabel: 'NORMAL',
      );
    }
  }

  void toggleLocationPermission() {
    _hasLocationPermission = !_hasLocationPermission;
    notifyListeners();
  }

  void toggleBackgroundLocation() {
    _hasBackgroundLocation = !_hasBackgroundLocation;
    notifyListeners();
  }
}
