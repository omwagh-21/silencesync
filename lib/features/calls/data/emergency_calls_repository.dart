import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../core/services/activity_service.dart';
import '../../rules/data/rule_engine_service.dart';
import '../../time_rules/domain/models/time_schedule.dart';

enum EmergencySoundBehavior {
  normalMaxVolume,
  normalStandard,
  vibrateOnly,
}

extension EmergencySoundBehaviorExtension on EmergencySoundBehavior {
  String get label {
    switch (this) {
      case EmergencySoundBehavior.normalMaxVolume:
        return 'Normal (Max Volume)';
      case EmergencySoundBehavior.normalStandard:
        return 'Normal (Current Volume)';
      case EmergencySoundBehavior.vibrateOnly:
        return 'Vibrate Only';
    }
  }

  SilenceMode get silenceMode {
    switch (this) {
      case EmergencySoundBehavior.normalMaxVolume:
      case EmergencySoundBehavior.normalStandard:
        return SilenceMode.normal;
      case EmergencySoundBehavior.vibrateOnly:
        return SilenceMode.vibrate;
    }
  }
}

class VipContact {
  final String id;
  final String name;
  final String phoneNumber;
  final String relationshipTag;
  final Color avatarColor;
  final bool isEnabled;
  final EmergencySoundBehavior behavior;
  final int priority;

  const VipContact({
    required this.id,
    required this.name,
    required this.phoneNumber,
    required this.relationshipTag,
    required this.avatarColor,
    this.isEnabled = true,
    this.behavior = EmergencySoundBehavior.normalMaxVolume,
    this.priority = 1,
  });

  String get initials {
    final parts = name.trim().split(RegExp(r'\s+'));
    if (parts.length >= 2) {
      return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
    }
    return name.isNotEmpty ? name[0].toUpperCase() : 'VIP';
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'phoneNumber': phoneNumber,
        'relationshipTag': relationshipTag,
        'avatarColor': avatarColor.toARGB32(),
        'isEnabled': isEnabled,
        'behavior': behavior.name,
        'priority': priority,
      };

  factory VipContact.fromJson(Map<String, dynamic> json) => VipContact(
        id: json['id'] as String,
        name: json['name'] as String,
        phoneNumber: json['phoneNumber'] as String,
        relationshipTag: json['relationshipTag'] as String? ?? 'Family',
        avatarColor: Color(json['avatarColor'] as int? ?? 0xFFE11D48),
        isEnabled: json['isEnabled'] as bool? ?? true,
        behavior: EmergencySoundBehavior.values.firstWhere(
          (b) => b.name == json['behavior'],
          orElse: () => EmergencySoundBehavior.normalMaxVolume,
        ),
        priority: json['priority'] as int? ?? 1,
      );

  VipContact copyWith({
    String? id,
    String? name,
    String? phoneNumber,
    String? relationshipTag,
    Color? avatarColor,
    bool? isEnabled,
    EmergencySoundBehavior? behavior,
    int? priority,
  }) {
    return VipContact(
      id: id ?? this.id,
      name: name ?? this.name,
      phoneNumber: phoneNumber ?? this.phoneNumber,
      relationshipTag: relationshipTag ?? this.relationshipTag,
      avatarColor: avatarColor ?? this.avatarColor,
      isEnabled: isEnabled ?? this.isEnabled,
      behavior: behavior ?? this.behavior,
      priority: priority ?? this.priority,
    );
  }
}

class CallRecord {
  final String normalizedNumber;
  final DateTime timestamp;

  const CallRecord({
    required this.normalizedNumber,
    required this.timestamp,
  });

  Map<String, dynamic> toJson() => {
        'number': normalizedNumber,
        'timestamp': timestamp.toIso8601String(),
      };

  factory CallRecord.fromJson(Map<String, dynamic> json) => CallRecord(
        normalizedNumber: json['number'] as String,
        timestamp: DateTime.parse(json['timestamp'] as String),
      );
}

class EmergencyCallsRepository extends ChangeNotifier {
  static const String _prefsVipKey = 'silencesync_vip_contacts';
  static const String _prefsRepeatEnabledKey = 'silencesync_repeat_calls_enabled';
  static const String _prefsRepeatWindowKey = 'silencesync_repeat_window_minutes';
  static const String _prefsRepeatCountKey = 'silencesync_repeat_required_count';
  static const String _prefsMaxVolKey = 'silencesync_max_vol_on_emergency';
  static const String _prefsVipBypassKey = 'silencesync_vip_bypass_enabled';
  static const String _prefsCallHistoryKey = 'silencesync_call_history';

  static final EmergencyCallsRepository _instance = EmergencyCallsRepository._internal();
  factory EmergencyCallsRepository() => _instance;
  EmergencyCallsRepository._internal();

  final RuleEngineService _ruleEngine = RuleEngineService();
  final ActivityService _activityService = ActivityService();

  List<VipContact> _vipContacts = _defaultVipContacts();
  bool _repeatCallsEnabled = true;
  int _repeatWindowMinutes = 5;
  int _requiredCallCount = 2; // e.g., 2 calls within window triggers override
  bool _maxVolumeOnEmergency = true;
  bool _vipBypassEnabled = true;
  final List<CallRecord> _recentCalls = [];
  bool _isInitialized = false;

  List<VipContact> get vipContacts => List.unmodifiable(_vipContacts);
  bool get repeatCallsEnabled => _repeatCallsEnabled;
  int get repeatWindowMinutes => _repeatWindowMinutes;
  int get requiredCallCount => _requiredCallCount;
  bool get maxVolumeOnEmergency => _maxVolumeOnEmergency;
  bool get vipBypassEnabled => _vipBypassEnabled;
  List<CallRecord> get recentCalls => List.unmodifiable(_recentCalls);

  Future<void> initialize() async {
    if (_isInitialized) return;
    _isInitialized = true;

    try {
      final prefs = await SharedPreferences.getInstance();
      _repeatCallsEnabled = prefs.getBool(_prefsRepeatEnabledKey) ?? true;
      _repeatWindowMinutes = prefs.getInt(_prefsRepeatWindowKey) ?? 5;
      _requiredCallCount = prefs.getInt(_prefsRepeatCountKey) ?? 2;
      _maxVolumeOnEmergency = prefs.getBool(_prefsMaxVolKey) ?? true;
      _vipBypassEnabled = prefs.getBool(_prefsVipBypassKey) ?? true;

      final vipJson = prefs.getString(_prefsVipKey);
      if (vipJson != null && vipJson.isNotEmpty) {
        final List<dynamic> list = jsonDecode(vipJson);
        _vipContacts = list.map((e) => VipContact.fromJson(e as Map<String, dynamic>)).toList();
      } else {
        _vipContacts = _defaultVipContacts();
        await _persistVips();
      }

      final callsJson = prefs.getString(_prefsCallHistoryKey);
      if (callsJson != null && callsJson.isNotEmpty) {
        final List<dynamic> list = jsonDecode(callsJson);
        final cutoff = DateTime.now().subtract(Duration(minutes: _repeatWindowMinutes * 2));
        _recentCalls.clear();
        for (final item in list) {
          final record = CallRecord.fromJson(item as Map<String, dynamic>);
          if (record.timestamp.isAfter(cutoff)) {
            _recentCalls.add(record);
          }
        }
      }
    } catch (e) {
      debugPrint('Error initializing EmergencyCallsRepository: $e');
      _vipContacts = _defaultVipContacts();
    }

    notifyListeners();
  }

  static List<VipContact> _defaultVipContacts() {
    return [
      const VipContact(
        id: 'vip_1',
        name: 'Mom (Family)',
        phoneNumber: '+1 (555) 234-5678',
        relationshipTag: 'Family',
        avatarColor: Color(0xFFE11D48),
        isEnabled: true,
        behavior: EmergencySoundBehavior.normalMaxVolume,
      ),
      const VipContact(
        id: 'vip_2',
        name: 'Sarah Jenkins',
        phoneNumber: '+1 (555) 987-6543',
        relationshipTag: 'Spouse',
        avatarColor: Color(0xFF9333EA),
        isEnabled: true,
        behavior: EmergencySoundBehavior.normalMaxVolume,
      ),
      const VipContact(
        id: 'vip_3',
        name: 'Dr. Michael Roberts',
        phoneNumber: '+1 (555) 412-8900',
        relationshipTag: 'Doctor / Clinic',
        avatarColor: Color(0xFF0284C7),
        isEnabled: true,
        behavior: EmergencySoundBehavior.normalMaxVolume,
      ),
    ];
  }

  /// Normalizes phone number by removing spaces, parentheses, dashes and plus symbols for reliable matching.
  static String normalizeNumber(String number) {
    return number.replaceAll(RegExp(r'[^0-9]'), '');
  }

  String normalizePhone(String number) => normalizeNumber(number);

  bool isVip(String number) => findMatchingVip(number) != null;

  void setRepeatCallsEnabled(bool enabled) => updateSettings(repeatCallsEnabled: enabled);

  void setRepeatCallIntervalMinutes(int minutes) => updateSettings(repeatWindowMinutes: minutes);

  void setRequiredCallCount(int count) => updateSettings(requiredCallCount: count);

  /// Checks if an incoming phone number matches a VIP contact.
  VipContact? findMatchingVip(String incomingNumber) {
    if (!_vipBypassEnabled) return null;
    final normalizedIncoming = normalizeNumber(incomingNumber);
    if (normalizedIncoming.isEmpty) return null;

    for (final vip in _vipContacts) {
      if (!vip.isEnabled) continue;
      final normalizedVip = normalizeNumber(vip.phoneNumber);
      if (normalizedVip.isEmpty) continue;

      // Match exact or suffix (to handle country code differences e.g. +91 9876543210 vs 9876543210)
      if (normalizedIncoming == normalizedVip ||
          (normalizedIncoming.length >= 7 && normalizedVip.endsWith(normalizedIncoming)) ||
          (normalizedVip.length >= 7 && normalizedIncoming.endsWith(normalizedVip))) {
        return vip;
      }
    }
    return null;
  }

  /// Evaluates an incoming call against VIP whitelist and repeat-caller logic.
  /// Returns a description of the action taken (e.g., 'VIP_BYPASS', 'REPEAT_CALLER_OVERRIDE', 'IGNORED').
  Future<String> processIncomingCall(String incomingNumber) async {
    final now = DateTime.now();
    final normalized = normalizeNumber(incomingNumber);
    if (normalized.isEmpty) return 'IGNORED';

    // 1. Check VIP Contact Bypass
    final vip = findMatchingVip(incomingNumber);
    if (vip != null) {
      await _ruleEngine.triggerEmergencyOverride(
        callerName: vip.name,
        reason: 'VIP Contact Emergency Bypass',
        duration: const Duration(minutes: 2),
        requestedMode: vip.behavior.silenceMode,
      );

      await _activityService.logActivity(
        title: 'VIP Call Bypass: ${vip.name}',
        subtitle: 'VIP caller detected. Quiet mode bypassed (${vip.behavior.label}).',
        type: ActivityType.call,
        statusLabel: 'VIP BYPASS',
      );

      return 'VIP_BYPASS';
    }

    // 2. Check Repeat Call Detection
    if (_repeatCallsEnabled) {
      // Clean up records older than window
      final windowStart = now.subtract(Duration(minutes: _repeatWindowMinutes));
      _recentCalls.removeWhere((c) => c.timestamp.isBefore(windowStart));

      // Count prior calls from this normalized number in the window
      final priorCalls = _recentCalls.where((c) {
        return c.normalizedNumber == normalized ||
            (c.normalizedNumber.length >= 7 && normalized.endsWith(c.normalizedNumber)) ||
            (normalized.length >= 7 && c.normalizedNumber.endsWith(normalized));
      }).length;

      // Add current call
      _recentCalls.add(CallRecord(normalizedNumber: normalized, timestamp: now));
      await _persistCallHistory();

      // Total calls including this one
      final totalCalls = priorCalls + 1;

      if (totalCalls >= _requiredCallCount) {
        // Repeat call threshold reached!
        final maskedNumber = _maskNumber(incomingNumber);
        await _ruleEngine.triggerEmergencyOverride(
          callerName: 'Repeat Caller ($maskedNumber)',
          reason: 'Called $totalCalls times in $_repeatWindowMinutes mins',
          duration: const Duration(minutes: 2),
          requestedMode: _maxVolumeOnEmergency ? SilenceMode.normal : SilenceMode.vibrate,
        );

        await _activityService.logActivity(
          title: 'Repeat Call Override ($totalCalls calls)',
          subtitle: 'Number called $totalCalls times within $_repeatWindowMinutes min window. Emergency ringer activated.',
          type: ActivityType.call,
          statusLabel: 'REPEAT OVERRIDE',
        );

        notifyListeners();
        return 'REPEAT_CALLER_OVERRIDE';
      }
    }

    notifyListeners();
    return 'IGNORED';
  }

  static String _maskNumber(String number) {
    final clean = number.trim();
    if (clean.length <= 4) return clean;
    return '***-${clean.substring(clean.length - 4)}';
  }

  Future<void> addVipContact(VipContact contact) async {
    _vipContacts.insert(0, contact);
    notifyListeners();
    await _persistVips();
    await _activityService.logActivity(
      title: 'Added VIP Contact: ${contact.name}',
      subtitle: '${contact.relationshipTag} · ${contact.behavior.label}',
      type: ActivityType.call,
      statusLabel: 'VIP ADDED',
    );
  }

  Future<void> updateVipContact(VipContact contact) async {
    final index = _vipContacts.indexWhere((c) => c.id == contact.id);
    if (index != -1) {
      _vipContacts[index] = contact;
      notifyListeners();
      await _persistVips();
    }
  }

  Future<void> toggleVipContact(String id, bool enabled) async {
    final index = _vipContacts.indexWhere((c) => c.id == id);
    if (index != -1) {
      final updated = _vipContacts[index].copyWith(isEnabled: enabled);
      _vipContacts[index] = updated;
      notifyListeners();
      await _persistVips();
      await _activityService.logActivity(
        title: '${enabled ? "Enabled" : "Disabled"} VIP: ${updated.name}',
        subtitle: enabled ? 'Emergency call bypass active.' : 'VIP bypass paused.',
        type: ActivityType.call,
        statusLabel: enabled ? 'ACTIVE' : 'MUTED',
      );
    }
  }

  Future<void> deleteVipContact(String id) async {
    final target = _vipContacts.firstWhere(
      (c) => c.id == id,
      orElse: () => const VipContact(
        id: '',
        name: 'Contact',
        phoneNumber: '',
        relationshipTag: '',
        avatarColor: Colors.grey,
      ),
    );
    _vipContacts.removeWhere((c) => c.id == id);
    notifyListeners();
    await _persistVips();
    await _activityService.logActivity(
      title: 'Removed VIP Contact: ${target.name}',
      subtitle: 'Removed from emergency bypass whitelist.',
      type: ActivityType.call,
      statusLabel: 'REMOVED',
    );
  }

  Future<void> updateSettings({
    bool? repeatCallsEnabled,
    int? repeatWindowMinutes,
    int? requiredCallCount,
    bool? maxVolumeOnEmergency,
    bool? vipBypassEnabled,
  }) async {
    if (repeatCallsEnabled != null) _repeatCallsEnabled = repeatCallsEnabled;
    if (repeatWindowMinutes != null) _repeatWindowMinutes = repeatWindowMinutes;
    if (requiredCallCount != null) _requiredCallCount = requiredCallCount;
    if (maxVolumeOnEmergency != null) _maxVolumeOnEmergency = maxVolumeOnEmergency;
    if (vipBypassEnabled != null) _vipBypassEnabled = vipBypassEnabled;

    notifyListeners();

    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_prefsRepeatEnabledKey, _repeatCallsEnabled);
    await prefs.setInt(_prefsRepeatWindowKey, _repeatWindowMinutes);
    await prefs.setInt(_prefsRepeatCountKey, _requiredCallCount);
    await prefs.setBool(_prefsMaxVolKey, _maxVolumeOnEmergency);
    await prefs.setBool(_prefsVipBypassKey, _vipBypassEnabled);
  }

  Future<void> _persistVips() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final jsonStr = jsonEncode(_vipContacts.map((c) => c.toJson()).toList());
      await prefs.setString(_prefsVipKey, jsonStr);
    } catch (e) {
      debugPrint('Error saving VIP contacts: $e');
    }
  }

  Future<void> _persistCallHistory() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final jsonStr = jsonEncode(_recentCalls.map((c) => c.toJson()).toList());
      await prefs.setString(_prefsCallHistoryKey, jsonStr);
    } catch (e) {
      debugPrint('Error saving call history: $e');
    }
  }

  Future<void> clearCallHistory() async {
    _recentCalls.clear();
    notifyListeners();
    await _persistCallHistory();
  }
}
