import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../core/services/activity_service.dart';
import '../../../core/services/sound_scheduler_service.dart';
import '../../../custom_config.dart';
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

enum CallType {
  incoming,
  missed,
  outgoing,
  emergencyOverride,
}

extension CallTypeExtension on CallType {
  String get label {
    switch (this) {
      case CallType.incoming:
        return 'Incoming';
      case CallType.missed:
        return 'Missed';
      case CallType.outgoing:
        return 'Outgoing';
      case CallType.emergencyOverride:
        return 'Emergency Override';
    }
  }

  IconData get icon {
    switch (this) {
      case CallType.incoming:
        return Icons.call_received_rounded;
      case CallType.missed:
        return Icons.call_missed_rounded;
      case CallType.outgoing:
        return Icons.call_made_rounded;
      case CallType.emergencyOverride:
        return Icons.notification_important_rounded;
    }
  }

  Color get color {
    switch (this) {
      case CallType.incoming:
        return const Color(0xFF10B981); // Emerald
      case CallType.missed:
        return const Color(0xFFEF4444); // Red
      case CallType.outgoing:
        return const Color(0xFF3B82F6); // Blue
      case CallType.emergencyOverride:
        return const Color(0xFFF59E0B); // Amber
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
  final bool isFavorite;

  const VipContact({
    required this.id,
    required this.name,
    required this.phoneNumber,
    required this.relationshipTag,
    required this.avatarColor,
    this.isEnabled = true,
    this.behavior = EmergencySoundBehavior.normalMaxVolume,
    this.priority = 1,
    this.isFavorite = false,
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
        'isFavorite': isFavorite,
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
        isFavorite: json['isFavorite'] as bool? ?? false,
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
    bool? isFavorite,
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
      isFavorite: isFavorite ?? this.isFavorite,
    );
  }
}

class MutedContact {
  final String id;
  final String name;
  final String phoneNumber;
  final bool isEnabled;
  final DateTime addedAt;

  const MutedContact({
    required this.id,
    required this.name,
    required this.phoneNumber,
    this.isEnabled = true,
    required this.addedAt,
  });

  String get initials {
    final parts = name.trim().split(RegExp(r'\s+'));
    if (parts.length >= 2 && parts[0].isNotEmpty && parts[1].isNotEmpty) {
      return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
    }
    return name.isNotEmpty ? name[0].toUpperCase() : 'M';
  }

  MutedContact copyWith({
    String? id,
    String? name,
    String? phoneNumber,
    bool? isEnabled,
    DateTime? addedAt,
  }) {
    return MutedContact(
      id: id ?? this.id,
      name: name ?? this.name,
      phoneNumber: phoneNumber ?? this.phoneNumber,
      isEnabled: isEnabled ?? this.isEnabled,
      addedAt: addedAt ?? this.addedAt,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'phoneNumber': phoneNumber,
        'isEnabled': isEnabled,
        'addedAt': addedAt.toIso8601String(),
      };

  factory MutedContact.fromJson(Map<String, dynamic> json) => MutedContact(
        id: json['id'] as String? ?? 'muted_${DateTime.now().millisecondsSinceEpoch}',
        name: json['name'] as String? ?? 'Contact',
        phoneNumber: json['phoneNumber'] as String? ?? '',
        isEnabled: json['isEnabled'] as bool? ?? true,
        addedAt: json['addedAt'] != null
            ? DateTime.parse(json['addedAt'] as String)
            : DateTime.now(),
      );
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

class CallHistoryEntry {
  final String id;
  final String callerName;
  final String phoneNumber;
  final CallType type;
  final DateTime timestamp;
  final bool bypassedSilentMode;
  final String? overrideReason;
  final bool isImportant;
  final int repeatCountInWindow;

  const CallHistoryEntry({
    required this.id,
    required this.callerName,
    required this.phoneNumber,
    required this.type,
    required this.timestamp,
    this.bypassedSilentMode = false,
    this.overrideReason,
    this.isImportant = false,
    this.repeatCountInWindow = 1,
  });

  String get formattedTime {
    final hour = timestamp.hour % 12 == 0 ? 12 : timestamp.hour % 12;
    final min = timestamp.minute.toString().padLeft(2, '0');
    final period = timestamp.hour >= 12 ? 'PM' : 'AM';
    return '$hour:$min $period';
  }

  String get relativeDate {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final callDate = DateTime(timestamp.year, timestamp.month, timestamp.day);
    final diff = today.difference(callDate).inDays;
    if (diff == 0) return 'Today';
    if (diff == 1) return 'Yesterday';
    return '${timestamp.day}/${timestamp.month}/${timestamp.year}';
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'callerName': callerName,
        'phoneNumber': phoneNumber,
        'type': type.name,
        'timestamp': timestamp.toIso8601String(),
        'bypassedSilentMode': bypassedSilentMode,
        'overrideReason': overrideReason,
        'isImportant': isImportant,
        'repeatCountInWindow': repeatCountInWindow,
      };

  factory CallHistoryEntry.fromJson(Map<String, dynamic> json) => CallHistoryEntry(
        id: json['id'] as String? ?? 'call_${DateTime.now().millisecondsSinceEpoch}',
        callerName: json['callerName'] as String? ?? 'Unknown Caller',
        phoneNumber: json['phoneNumber'] as String? ?? '',
        type: CallType.values.firstWhere(
          (t) => t.name == json['type'],
          orElse: () => CallType.incoming,
        ),
        timestamp: json['timestamp'] != null
            ? DateTime.parse(json['timestamp'] as String)
            : DateTime.now(),
        bypassedSilentMode: json['bypassedSilentMode'] as bool? ?? false,
        overrideReason: json['overrideReason'] as String?,
        isImportant: json['isImportant'] as bool? ?? false,
        repeatCountInWindow: (json['repeatCountInWindow'] as num?)?.toInt() ?? 1,
      );
}

class MissedCallAlert {
  final String id;
  final String callerName;
  final String phoneNumber;
  final DateTime timestamp;
  final String routineTitle;

  const MissedCallAlert({
    required this.id,
    required this.callerName,
    required this.phoneNumber,
    required this.timestamp,
    required this.routineTitle,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'callerName': callerName,
        'phoneNumber': phoneNumber,
        'timestamp': timestamp.toIso8601String(),
        'routineTitle': routineTitle,
      };

  factory MissedCallAlert.fromJson(Map<String, dynamic> json) => MissedCallAlert(
        id: json['id'] as String,
        callerName: json['callerName'] as String,
        phoneNumber: json['phoneNumber'] as String,
        timestamp: DateTime.parse(json['timestamp'] as String),
        routineTitle: json['routineTitle'] as String? ?? 'Quiet Routine',
      );
}

class EmergencyCallsRepository extends ChangeNotifier {
  static const String _prefsVipKey = 'silencesync_vip_contacts';
  static const String _prefsRepeatEnabledKey = 'silencesync_repeat_calls_enabled';
  static const String _prefsRepeatWindowKey = 'silencesync_repeat_window_minutes';
  static const String _prefsRepeatCountKey = 'silencesync_repeat_required_count';
  static const String _prefsMaxVolKey = 'silencesync_max_vol_on_emergency';
  static const String _prefsVipBypassKey = 'silencesync_vip_bypass_enabled';
  static const String _prefsPriorityCallingKey = 'silencesync_priority_calling_enabled';
  static const String _prefsMissedAlertsKey = 'silencesync_missed_alerts_enabled';
  static const String _prefsEmergencyNotifKey = 'silencesync_emergency_notif_enabled';
  static const String _prefsTempOverrideKey = 'silencesync_temp_override_minutes';
  static const String _prefsCallHistoryKey = 'silencesync_call_history';
  static const String _prefsCallHistoryFullKey = 'silencesync_call_history_full';
  static const String _prefsMissedSilentKey = 'silencesync_missed_silent_calls';
  static const String _prefsFlipEnabledKey = 'silencesync_flip_to_silence_enabled';
  static const String _prefsFlipModeKey = 'silencesync_flip_silence_mode';
  static const String _prefsFlipVibrateKey = 'silencesync_flip_vibrate_feedback';

  // Muted Contacts Safeguard (Always-Silent Calls & Messages)
  static const String _prefsMutedContactsKey = 'silencesync_muted_contacts';
  static const String _prefsMutedContactsEnabledKey = 'silencesync_muted_contacts_enabled';
  static const String _prefsMutedContactsMuteSmsKey = 'silencesync_muted_contacts_mute_sms';

  static final EmergencyCallsRepository _instance = EmergencyCallsRepository._internal();
  factory EmergencyCallsRepository() => _instance;
  EmergencyCallsRepository._internal();

  final RuleEngineService _ruleEngine = RuleEngineService();
  final ActivityService _activityService = ActivityService();
  final SoundSchedulerService _soundService = SoundSchedulerService();

  List<VipContact> _vipContacts = [];
  bool _repeatCallsEnabled = true;
  int _repeatWindowMinutes = 5;
  int _requiredCallCount = 2; // e.g., 2 calls within window triggers override
  bool _maxVolumeOnEmergency = true;
  bool _vipBypassEnabled = true;
  bool _priorityCallingEnabled = true;
  bool _missedCallAlertsEnabled = true;
  bool _emergencyNotificationEnabled = true;
  int _temporaryOverrideMinutes = 2;

  // Flip to Silence (Face-Down on Table)
  bool _flipToSilenceEnabled = true;
  SilenceMode _flipSilenceMode = SilenceMode.silent;
  bool _flipVibrateFeedback = true;
  bool _isCurrentlyFlipped = false;

  // Muted Contacts (Always-Silent Calls & Messages)
  List<MutedContact> _mutedContacts = [];
  bool _mutedContactsEnabled = true;
  bool _muteMessagesFromMutedContacts = true;

  final List<CallRecord> _recentCalls = [];
  final List<CallHistoryEntry> _callHistory = [];
  final List<MissedCallAlert> _missedSilentAlerts = [];
  bool _isInitialized = false;

  List<VipContact> get vipContacts => List.unmodifiable(_vipContacts);
  bool get repeatCallsEnabled => _repeatCallsEnabled;
  int get repeatWindowMinutes => _repeatWindowMinutes;
  int get requiredCallCount => _requiredCallCount;
  bool get maxVolumeOnEmergency => _maxVolumeOnEmergency;
  bool get vipBypassEnabled => _vipBypassEnabled;
  bool get priorityCallingEnabled => _priorityCallingEnabled;
  bool get missedCallAlertsEnabled => _missedCallAlertsEnabled;
  bool get emergencyNotificationEnabled => _emergencyNotificationEnabled;
  int get temporaryOverrideMinutes => _temporaryOverrideMinutes;

  bool get flipToSilenceEnabled => _flipToSilenceEnabled;
  SilenceMode get flipSilenceMode => _flipSilenceMode;
  bool get flipVibrateFeedback => _flipVibrateFeedback;
  bool get isCurrentlyFlipped => _isCurrentlyFlipped;

  List<MutedContact> get mutedContacts => List.unmodifiable(_mutedContacts);
  bool get mutedContactsEnabled => _mutedContactsEnabled;
  bool get muteMessagesFromMutedContacts => _muteMessagesFromMutedContacts;

  List<CallRecord> get recentCalls => List.unmodifiable(_recentCalls);
  List<CallHistoryEntry> get callHistory => List.unmodifiable(_callHistory);
  List<MissedCallAlert> get missedSilentAlerts => List.unmodifiable(_missedSilentAlerts);

  int get unreadMissedAlertsCount => _missedSilentAlerts.length;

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
      _priorityCallingEnabled = prefs.getBool(_prefsPriorityCallingKey) ?? true;
      _missedCallAlertsEnabled = prefs.getBool(_prefsMissedAlertsKey) ?? true;
      _emergencyNotificationEnabled = prefs.getBool(_prefsEmergencyNotifKey) ?? true;
      _temporaryOverrideMinutes = prefs.getInt(_prefsTempOverrideKey) ?? 2;

      _flipToSilenceEnabled = prefs.getBool(_prefsFlipEnabledKey) ?? true;
      final flipModeStr = prefs.getString(_prefsFlipModeKey) ?? 'silent';
      _flipSilenceMode = SilenceMode.fromCode(flipModeStr);
      _flipVibrateFeedback = prefs.getBool(_prefsFlipVibrateKey) ?? true;

      _mutedContactsEnabled = prefs.getBool(_prefsMutedContactsEnabledKey) ?? true;
      _muteMessagesFromMutedContacts = prefs.getBool(_prefsMutedContactsMuteSmsKey) ?? true;

      final mutedJson = prefs.getString(_prefsMutedContactsKey);
      if (mutedJson != null && mutedJson.isNotEmpty) {
        final List<dynamic> list = jsonDecode(mutedJson);
        _mutedContacts = list.map((e) => MutedContact.fromJson(e as Map<String, dynamic>)).toList();
      } else {
        _mutedContacts = [];
      }

      // Wire flip listener from native sensors
      _soundService.onFlipStateChanged = (isFlipped) {
        updateFlipState(isFlipped);
      };
      // Synchronize native background flip listener
      await _soundService.setFlipToSilenceEnabled(_flipToSilenceEnabled, mode: _flipSilenceMode.name.toUpperCase());

      final vipJson = prefs.getString(_prefsVipKey);
      if (vipJson != null && vipJson.isNotEmpty) {
        final List<dynamic> list = jsonDecode(vipJson);
        _vipContacts = list.map((e) => VipContact.fromJson(e as Map<String, dynamic>)).toList();
        // Purge any dummy sample contacts from previously saved preferences
        _vipContacts.removeWhere((c) =>
            c.id == 'vip_1' ||
            c.id == 'vip_2' ||
            c.id == 'vip_3' ||
            c.name.contains('Mom (Family)') ||
            c.name.contains('Sarah Jenkins') ||
            c.name.contains('Dr. Michael Roberts'));
        await _persistVips();
      } else {
        _vipContacts = [];
        await _persistVips();
      }

      // Load sliding window call timestamps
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

      // Load full call history log
      final historyJson = prefs.getString(_prefsCallHistoryFullKey);
      if (historyJson != null && historyJson.isNotEmpty) {
        final List<dynamic> list = jsonDecode(historyJson);
        _callHistory.clear();
        _callHistory.addAll(list.map((e) => CallHistoryEntry.fromJson(e as Map<String, dynamic>)));
        _callHistory.removeWhere((c) => c.id.startsWith('call_init_'));
        await _persistFullCallHistory();
      } else {
        _callHistory.clear();
      }

      // Load missed silent calls
      final missedJson = prefs.getString(_prefsMissedSilentKey);
      if (missedJson != null && missedJson.isNotEmpty) {
        final List<dynamic> list = jsonDecode(missedJson);
        _missedSilentAlerts.clear();
        _missedSilentAlerts.addAll(list.map((e) => MissedCallAlert.fromJson(e as Map<String, dynamic>)));
      }
    } catch (e) {
      debugPrint('Error initializing EmergencyCallsRepository: $e');
      _vipContacts = [];
      _callHistory.clear();
    }

    notifyListeners();
  }

  // Device Contacts Helper Methods
  Future<bool> isContactsPermissionGranted() => _soundService.isContactsPermissionGranted();
  Future<bool> requestContactsPermission() => _soundService.requestContactsPermission();
  Future<Map<String, String>?> pickContactFromDevice() => _soundService.pickContactFromDevice();
  Future<List<Map<String, String>>> getDeviceContacts() => _soundService.getDeviceContacts();

  // Flip to Silence (Face-Down on Table) Methods
  Future<void> setFlipToSilenceEnabled(bool enabled) async {
    _flipToSilenceEnabled = enabled;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_prefsFlipEnabledKey, enabled);
    await _soundService.setFlipToSilenceEnabled(enabled, mode: _flipSilenceMode.name.toUpperCase());
  }

  Future<void> setFlipSilenceMode(SilenceMode mode) async {
    _flipSilenceMode = mode;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefsFlipModeKey, mode.name);
    await _soundService.setFlipToSilenceEnabled(_flipToSilenceEnabled, mode: mode.name.toUpperCase());
  }

  Future<void> setFlipVibrateFeedback(bool enabled) async {
    _flipVibrateFeedback = enabled;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_prefsFlipVibrateKey, enabled);
  }

  void updateFlipState(bool isFlipped) {
    if (_isCurrentlyFlipped != isFlipped) {
      _isCurrentlyFlipped = isFlipped;
      notifyListeners();
    }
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
  void setPriorityCallingEnabled(bool enabled) => updateSettings(priorityCallingEnabled: enabled);
  void setMissedCallAlertsEnabled(bool enabled) => updateSettings(missedCallAlertsEnabled: enabled);

  /// Checks if an incoming phone number matches a VIP contact.
  VipContact? findMatchingVip(String incomingNumber) {
    if (!_vipBypassEnabled) return null;
    final normalizedIncoming = normalizeNumber(incomingNumber);
    if (normalizedIncoming.isEmpty) return null;

    for (final vip in _vipContacts) {
      if (!vip.isEnabled) continue;
      final normalizedVip = normalizeNumber(vip.phoneNumber);
      if (normalizedVip.isEmpty) continue;

      if (normalizedIncoming == normalizedVip ||
          (normalizedIncoming.length >= 7 && normalizedVip.endsWith(normalizedIncoming)) ||
          (normalizedVip.length >= 7 && normalizedIncoming.endsWith(normalizedVip))) {
        return vip;
      }
    }
    return null;
  }

  /// Identifies if a caller qualifies as an Important Caller (repeated calls or high frequency).
  bool isImportantCaller(String incomingNumber) {
    final normalized = normalizeNumber(incomingNumber);
    if (normalized.isEmpty) return false;

    // Check VIP or favorite
    final vip = findMatchingVip(incomingNumber);
    if (vip != null && (vip.isFavorite || vip.relationshipTag == 'Family' || vip.relationshipTag == 'Spouse')) {
      return true;
    }

    // Check prior call frequency in history
    final historyCount = _callHistory.where((c) {
      final cNorm = normalizeNumber(c.phoneNumber);
      return cNorm == normalized ||
          (cNorm.length >= 7 && normalized.endsWith(cNorm)) ||
          (normalized.length >= 7 && cNorm.endsWith(normalized));
    }).length;

    return historyCount >= 2;
  }

  /// Evaluates an incoming call against VIP whitelist, priority calling, and repeat-caller logic.
  /// Returns 'VIP_BYPASS', 'REPEAT_CALLER_OVERRIDE', or 'IGNORED'.
  Future<String> processIncomingCall(
    String incomingNumber, {
    String? callerName,
    bool isAnswered = false,
  }) async {
    final now = DateTime.now();
    final normalized = normalizeNumber(incomingNumber);
    if (normalized.isEmpty) return 'IGNORED';

    final effectiveCallerName = callerName ?? (findMatchingVip(incomingNumber)?.name ?? incomingNumber);

    // 0. Check Muted Contacts Safeguard (ALWAYS silent whether routine or silent mode is ON or OFF)
    final mutedContact = findMatchingMutedContact(incomingNumber);
    if (mutedContact != null) {
      await _activityService.logActivity(
        title: 'Muted Call Silenced: ${mutedContact.name}',
        subtitle: 'Call from muted contact silenced automatically.',
        type: ActivityType.call,
        statusLabel: 'SILENCED',
      );
      return 'MUTED_CONTACT_SILENCED';
    }

    // 1. Check VIP Contact Bypass (and Priority Calling)
    final vip = findMatchingVip(incomingNumber);
    if (vip != null) {
      await _ruleEngine.triggerEmergencyOverride(
        callerName: vip.name,
        reason: 'VIP Contact Emergency Bypass (${vip.relationshipTag})',
        duration: Duration(minutes: _temporaryOverrideMinutes),
        requestedMode: vip.behavior.silenceMode,
      );

      await _activityService.logActivity(
        title: CustomConfig.formatMessage(
          CustomConfig.notifVipBypassTitle,
          {'name': vip.name},
        ),
        subtitle: CustomConfig.formatMessage(
          CustomConfig.notifVipBypassBody,
          {'behavior': vip.behavior.label},
        ),
        type: ActivityType.call,
        statusLabel: 'VIP BYPASS',
      );

      // Record to full history
      final historyEntry = CallHistoryEntry(
        id: 'call_${DateTime.now().millisecondsSinceEpoch}',
        callerName: vip.name,
        phoneNumber: incomingNumber,
        type: CallType.emergencyOverride,
        timestamp: now,
        bypassedSilentMode: true,
        overrideReason: 'VIP Contact (${vip.relationshipTag})',
        isImportant: true,
        repeatCountInWindow: 1,
      );
      await logCallEntry(historyEntry);

      return 'VIP_BYPASS';
    }

    // 2. Check Repeat Call Detection
    if (_repeatCallsEnabled) {
      final windowStart = now.subtract(Duration(minutes: _repeatWindowMinutes));
      _recentCalls.removeWhere((c) => c.timestamp.isBefore(windowStart));

      final priorCalls = _recentCalls.where((c) {
        return c.normalizedNumber == normalized ||
            (c.normalizedNumber.length >= 7 && normalized.endsWith(c.normalizedNumber)) ||
            (normalized.length >= 7 && c.normalizedNumber.endsWith(normalized));
      }).length;

      _recentCalls.add(CallRecord(normalizedNumber: normalized, timestamp: now));
      await _persistCallHistory();

      final totalCalls = priorCalls + 1;

      if (totalCalls >= _requiredCallCount) {
        final maskedNumber = _maskNumber(incomingNumber);
        final reason = 'Repeated caller ($totalCalls calls in $_repeatWindowMinutes mins)';

        await _ruleEngine.triggerEmergencyOverride(
          callerName: 'Repeat Caller ($maskedNumber)',
          reason: reason,
          duration: Duration(minutes: _temporaryOverrideMinutes),
          requestedMode: _maxVolumeOnEmergency ? SilenceMode.normal : SilenceMode.vibrate,
        );

        await _activityService.logActivity(
          title: CustomConfig.formatMessage(
            CustomConfig.notifRepeatCallTitle,
            {'count': totalCalls.toString()},
          ),
          subtitle: CustomConfig.formatMessage(
            CustomConfig.notifRepeatCallBody,
            {
              'count': totalCalls.toString(),
              'minutes': _repeatWindowMinutes.toString(),
            },
          ),
          type: ActivityType.call,
          statusLabel: 'REPEAT OVERRIDE',
        );

        final historyEntry = CallHistoryEntry(
          id: 'call_${DateTime.now().millisecondsSinceEpoch}',
          callerName: effectiveCallerName,
          phoneNumber: incomingNumber,
          type: CallType.emergencyOverride,
          timestamp: now,
          bypassedSilentMode: true,
          overrideReason: 'Repeat Caller ($totalCalls calls in $_repeatWindowMinutes min)',
          isImportant: true,
          repeatCountInWindow: totalCalls,
        );
        await logCallEntry(historyEntry);

        notifyListeners();
        return 'REPEAT_CALLER_OVERRIDE';
      }
    }

    // 3. Normal / Non-bypassed Call
    final isImportant = isImportantCaller(incomingNumber);
    final isSilentActive = _ruleEngine.currentEffectiveMode != SilenceMode.normal;

    final historyEntry = CallHistoryEntry(
      id: 'call_${DateTime.now().millisecondsSinceEpoch}',
      callerName: effectiveCallerName,
      phoneNumber: incomingNumber,
      type: isAnswered ? CallType.incoming : (isSilentActive ? CallType.missed : CallType.incoming),
      timestamp: now,
      bypassedSilentMode: false,
      overrideReason: null,
      isImportant: isImportant,
      repeatCountInWindow: 1,
    );
    await logCallEntry(historyEntry);

    // If silent mode was active and call was missed, record to missed silent alerts
    if (isSilentActive && !isAnswered && _missedCallAlertsEnabled) {
      final activeRuleTitle = _ruleEngine.winningRule?.title ?? 'Scheduled Silent Mode';
      final alert = MissedCallAlert(
        id: 'alert_${DateTime.now().millisecondsSinceEpoch}',
        callerName: effectiveCallerName,
        phoneNumber: incomingNumber,
        timestamp: now,
        routineTitle: activeRuleTitle,
      );
      _missedSilentAlerts.insert(0, alert);
      await _persistMissedSilentAlerts();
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

  Future<void> logCallEntry(CallHistoryEntry entry) async {
    _callHistory.insert(0, entry);
    if (_callHistory.length > 100) {
      _callHistory.removeRange(100, _callHistory.length);
    }
    notifyListeners();
    await _persistFullCallHistory();
  }

  Future<void> updateSettings({
    bool? repeatCallsEnabled,
    int? repeatWindowMinutes,
    int? requiredCallCount,
    bool? maxVolumeOnEmergency,
    bool? vipBypassEnabled,
    bool? priorityCallingEnabled,
    bool? missedCallAlertsEnabled,
    bool? emergencyNotificationEnabled,
    int? temporaryOverrideMinutes,
  }) async {
    if (repeatCallsEnabled != null) _repeatCallsEnabled = repeatCallsEnabled;
    if (repeatWindowMinutes != null) _repeatWindowMinutes = repeatWindowMinutes;
    if (requiredCallCount != null) _requiredCallCount = requiredCallCount;
    if (maxVolumeOnEmergency != null) _maxVolumeOnEmergency = maxVolumeOnEmergency;
    if (vipBypassEnabled != null) _vipBypassEnabled = vipBypassEnabled;
    if (priorityCallingEnabled != null) _priorityCallingEnabled = priorityCallingEnabled;
    if (missedCallAlertsEnabled != null) _missedCallAlertsEnabled = missedCallAlertsEnabled;
    if (emergencyNotificationEnabled != null) _emergencyNotificationEnabled = emergencyNotificationEnabled;
    if (temporaryOverrideMinutes != null) _temporaryOverrideMinutes = temporaryOverrideMinutes;

    notifyListeners();

    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_prefsRepeatEnabledKey, _repeatCallsEnabled);
    await prefs.setInt(_prefsRepeatWindowKey, _repeatWindowMinutes);
    await prefs.setInt(_prefsRepeatCountKey, _requiredCallCount);
    await prefs.setBool(_prefsMaxVolKey, _maxVolumeOnEmergency);
    await prefs.setBool(_prefsVipBypassKey, _vipBypassEnabled);
    await prefs.setBool(_prefsPriorityCallingKey, _priorityCallingEnabled);
    await prefs.setBool(_prefsMissedAlertsKey, _missedCallAlertsEnabled);
    await prefs.setBool(_prefsEmergencyNotifKey, _emergencyNotificationEnabled);
    await prefs.setInt(_prefsTempOverrideKey, _temporaryOverrideMinutes);
  }

  Future<void> clearMissedSilentAlerts() async {
    _missedSilentAlerts.clear();
    notifyListeners();
    await _persistMissedSilentAlerts();
  }

  Future<void> clearCallHistory() async {
    _callHistory.clear();
    _recentCalls.clear();
    notifyListeners();
    await _persistCallHistory();
    await _persistFullCallHistory();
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
      debugPrint('Error saving sliding call history: $e');
    }
  }

  Future<void> _persistFullCallHistory() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final jsonStr = jsonEncode(_callHistory.map((c) => c.toJson()).toList());
      await prefs.setString(_prefsCallHistoryFullKey, jsonStr);
    } catch (e) {
      debugPrint('Error saving full call history: $e');
    }
  }

  Future<void> _persistMissedSilentAlerts() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final jsonStr = jsonEncode(_missedSilentAlerts.map((c) => c.toJson()).toList());
      await prefs.setString(_prefsMissedSilentKey, jsonStr);
    } catch (e) {
      debugPrint('Error saving missed silent alerts: $e');
    }
  }

  // ── Muted Contacts Safeguard API ──

  Future<void> setMutedContactsEnabled(bool enabled) async {
    _mutedContactsEnabled = enabled;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_prefsMutedContactsEnabledKey, enabled);
  }

  Future<void> setMuteMessagesFromMutedContacts(bool enabled) async {
    _muteMessagesFromMutedContacts = enabled;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_prefsMutedContactsMuteSmsKey, enabled);
  }

  Future<void> addMutedContact({required String name, required String phoneNumber}) async {
    final cleanPhone = phoneNumber.trim();
    if (cleanPhone.isEmpty) return;

    final newContact = MutedContact(
      id: 'muted_${DateTime.now().millisecondsSinceEpoch}',
      name: name.trim().isEmpty ? cleanPhone : name.trim(),
      phoneNumber: cleanPhone,
      isEnabled: true,
      addedAt: DateTime.now(),
    );

    _mutedContacts.insert(0, newContact);
    notifyListeners();
    await _persistMutedContacts();

    await _activityService.logActivity(
      title: 'Muted Contact Added: ${newContact.name}',
      subtitle: 'Calls and alerts from this contact will always be silenced.',
      type: ActivityType.call,
      statusLabel: 'MUTED',
    );
  }

  Future<void> toggleMutedContact(String id, bool enabled) async {
    final index = _mutedContacts.indexWhere((c) => c.id == id);
    if (index != -1) {
      final updated = _mutedContacts[index].copyWith(isEnabled: enabled);
      _mutedContacts[index] = updated;
      notifyListeners();
      await _persistMutedContacts();
    }
  }

  Future<void> deleteMutedContact(String id) async {
    _mutedContacts.removeWhere((c) => c.id == id);
    notifyListeners();
    await _persistMutedContacts();
  }

  MutedContact? findMatchingMutedContact(String incomingNumber) {
    if (!_mutedContactsEnabled) return null;
    final normalizedIncoming = normalizeNumber(incomingNumber);
    if (normalizedIncoming.isEmpty) return null;

    for (final contact in _mutedContacts) {
      if (!contact.isEnabled) continue;
      final normalized = normalizeNumber(contact.phoneNumber);
      if (normalized.isEmpty) continue;

      if (normalizedIncoming == normalized ||
          (normalizedIncoming.length >= 7 && normalized.endsWith(normalizedIncoming)) ||
          (normalized.length >= 7 && normalizedIncoming.endsWith(normalized))) {
        return contact;
      }
    }
    return null;
  }

  Future<void> _persistMutedContacts() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final jsonStr = jsonEncode(_mutedContacts.map((c) => c.toJson()).toList());
      await prefs.setString(_prefsMutedContactsKey, jsonStr);
      await prefs.setBool(_prefsMutedContactsEnabledKey, _mutedContactsEnabled);
      await prefs.setBool(_prefsMutedContactsMuteSmsKey, _muteMessagesFromMutedContacts);
    } catch (e) {
      debugPrint('Error saving muted contacts: $e');
    }
  }
}
