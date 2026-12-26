import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../core/services/activity_service.dart';
import '../../../core/services/sound_scheduler_service.dart';
import '../../../custom_config.dart';
import '../../rules/data/rule_engine_service.dart';
import '../../rules/domain/models/active_rule.dart';
import '../../time_rules/domain/models/time_schedule.dart';

class MeetingEventItem {
  final String id;
  final String title;
  final String calendarName;
  final String location;
  final DateTime startTime;
  final DateTime endTime;
  final bool isBusy;
  final bool isEnabled;
  final SilenceMode silenceMode;

  const MeetingEventItem({
    required this.id,
    required this.title,
    required this.calendarName,
    required this.location,
    required this.startTime,
    required this.endTime,
    this.isBusy = true,
    this.isEnabled = true,
    this.silenceMode = SilenceMode.silent,
  });

  bool isCurrentlyActive([int bufferMinutes = 0]) {
    final now = DateTime.now();
    final effectiveStart = startTime.subtract(Duration(minutes: bufferMinutes));
    return now.isAfter(effectiveStart) && now.isBefore(endTime);
  }

  String get formattedDate {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final meetingDay = DateTime(startTime.year, startTime.month, startTime.day);

    final diff = meetingDay.difference(today).inDays;
    if (diff == 0) return 'Today';
    if (diff == 1) return 'Tomorrow';
    if (diff == -1) return 'Yesterday';

    return CustomConfig.formatDate(
      startTime,
      pattern: CustomConfig.shortDateFormatPattern,
    );
  }

  String get formattedTime {
    return CustomConfig.formatTimeRange(
      startTime.hour,
      startTime.minute,
      endTime.hour,
      endTime.minute,
    );
  }

  String get relativeLabel {
    final now = DateTime.now();
    if (now.isAfter(startTime) && now.isBefore(endTime)) {
      return 'In progress';
    }
    if (now.isAfter(endTime)) {
      return 'Completed';
    }

    final diff = startTime.difference(now);
    if (diff.inMinutes < 60) {
      return 'Starts in ${diff.inMinutes} mins';
    } else if (diff.inHours < 24) {
      return 'Starts in ${diff.inHours} hrs';
    } else {
      final days = diff.inDays;
      return days == 1 ? 'Starts tomorrow' : 'In $days days';
    }
  }

  int get durationMinutes => endTime.difference(startTime).inMinutes;

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'calendarName': calendarName,
        'location': location,
        'startTime': startTime.toIso8601String(),
        'endTime': endTime.toIso8601String(),
        'isBusy': isBusy,
        'isEnabled': isEnabled,
        'silenceMode': silenceMode.name,
      };

  factory MeetingEventItem.fromJson(Map<String, dynamic> json) => MeetingEventItem(
        id: json['id'] as String,
        title: json['title'] as String,
        calendarName: json['calendarName'] as String? ?? 'Device Calendar',
        location: json['location'] as String? ?? 'Online',
        startTime: DateTime.parse(json['startTime'] as String),
        endTime: DateTime.parse(json['endTime'] as String),
        isBusy: json['isBusy'] as bool? ?? true,
        isEnabled: json['isEnabled'] as bool? ?? true,
        silenceMode: SilenceMode.values.firstWhere(
          (m) => m.name == json['silenceMode'],
          orElse: () => SilenceMode.silent,
        ),
      );

  MeetingEventItem copyWith({
    String? id,
    String? title,
    String? calendarName,
    String? location,
    DateTime? startTime,
    DateTime? endTime,
    bool? isBusy,
    bool? isEnabled,
    SilenceMode? silenceMode,
  }) {
    return MeetingEventItem(
      id: id ?? this.id,
      title: title ?? this.title,
      calendarName: calendarName ?? this.calendarName,
      location: location ?? this.location,
      startTime: startTime ?? this.startTime,
      endTime: endTime ?? this.endTime,
      isBusy: isBusy ?? this.isBusy,
      isEnabled: isEnabled ?? this.isEnabled,
      silenceMode: silenceMode ?? this.silenceMode,
    );
  }
}

class MeetingRepository extends ChangeNotifier {
  static const String _prefsKey = 'silencesync_meetings';
  static const String _syncKey = 'silencesync_meeting_sync_enabled';
  static const String _bufferKey = 'silencesync_meeting_buffer_minutes';
  static const String _modeKey = 'silencesync_meeting_silence_mode';
  static const String _onlyBusyKey = 'silencesync_meeting_only_busy';

  static final MeetingRepository _instance = MeetingRepository._internal();
  factory MeetingRepository() => _instance;
  MeetingRepository._internal();

  final SoundSchedulerService _soundService = SoundSchedulerService();
  final ActivityService _activityService = ActivityService();

  List<MeetingEventItem> _meetings = [];
  bool _calendarSyncEnabled = true;
  int _bufferMinutes = 5;
  SilenceMode _defaultSilenceMode = SilenceMode.silent;
  bool _onlyBusyEvents = true;
  Timer? _activeMeetingCheckerTimer;
  String? _currentlyActiveMeetingId;

  List<MeetingEventItem> get meetings => List.unmodifiable(_meetings);
  bool get calendarSyncEnabled => _calendarSyncEnabled;
  int get bufferMinutes => _bufferMinutes;
  SilenceMode get defaultSilenceMode => _defaultSilenceMode;
  bool get onlyBusyEvents => _onlyBusyEvents;
  String? get currentlyActiveMeetingId => _currentlyActiveMeetingId;

  MeetingEventItem? get activeMeeting {
    try {
      return _meetings.firstWhere((m) => m.isEnabled && m.isCurrentlyActive(_bufferMinutes));
    } catch (_) {
      return null;
    }
  }

  Future<void> initialize() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _calendarSyncEnabled = prefs.getBool(_syncKey) ?? true;
      _bufferMinutes = prefs.getInt(_bufferKey) ?? 5;
      _onlyBusyEvents = prefs.getBool(_onlyBusyKey) ?? true;
      final modeName = prefs.getString(_modeKey);
      if (modeName != null) {
        _defaultSilenceMode = SilenceMode.values.firstWhere(
          (m) => m.name == modeName,
          orElse: () => SilenceMode.silent,
        );
      }

      final jsonStr = prefs.getString(_prefsKey);
      if (jsonStr != null && jsonStr.isNotEmpty) {
        final List<dynamic> list = jsonDecode(jsonStr);
        _meetings = list.map((e) => MeetingEventItem.fromJson(e as Map<String, dynamic>)).toList();
        // Ensure sample meeting meet_default is OFF by default
        final sampleIdx = _meetings.indexWhere((m) => m.id == 'meet_default');
        final sampleMigrated = prefs.getBool('silencesync_sample_meeting_off_migrated_v3') ?? false;
        if (sampleIdx != -1 && !sampleMigrated) {
          _meetings[sampleIdx] = _meetings[sampleIdx].copyWith(isEnabled: false);
          await prefs.setBool('silencesync_sample_meeting_off_migrated_v3', true);
          await _persist();
        }
      } else {
        // Initial sample meeting - OFF by default
        final now = DateTime.now();
        _meetings = [
          MeetingEventItem(
            id: 'meet_default',
            title: 'Project Architecture & Progress Sync',
            calendarName: 'Work (Google Calendar)',
            location: 'Google Meet',
            startTime: now.add(const Duration(minutes: 30)),
            endTime: now.add(const Duration(minutes: 90)),
            isBusy: true,
            isEnabled: false,
            silenceMode: SilenceMode.silent,
          ),
        ];
        await _persist();
      }

      notifyListeners();
      _startMeetingMonitoring();
    } catch (e) {
      debugPrint('Error initializing MeetingRepository: $e');
    }
  }

  void _startMeetingMonitoring() {
    _activeMeetingCheckerTimer?.cancel();
    final isTest = WidgetsBinding.instance.runtimeType.toString().toLowerCase().contains('test');
    if (!isTest) {
      _checkAndApplyActiveMeeting();
      _activeMeetingCheckerTimer = Timer.periodic(const Duration(seconds: 15), (_) {
        _checkAndApplyActiveMeeting();
      });
    }
  }

  Future<void> _checkAndApplyActiveMeeting() async {
    if (!_calendarSyncEnabled) {
      if (_currentlyActiveMeetingId != null) {
        await RuleEngineService().removeRule(_currentlyActiveMeetingId!);
        _currentlyActiveMeetingId = null;
        notifyListeners();
      }
      return;
    }

    final active = activeMeeting;
    if (active != null) {
      if (_currentlyActiveMeetingId != active.id) {
        _currentlyActiveMeetingId = active.id;
        await RuleEngineService().registerRule(
          ActiveRule(
            id: active.id,
            title: active.title,
            source: RuleSource.meeting,
            requestedMode: active.silenceMode,
            priority: RuleSource.meeting.defaultPriority,
            activatedAt: DateTime.now(),
            expiresAt: active.endTime,
            details: '${active.formattedTime} · ${active.calendarName}',
          ),
        );
        await _activityService.logActivity(
          title: CustomConfig.formatMessage(
            CustomConfig.notifMeetingStartedTitle,
            {'title': active.title},
          ),
          subtitle: CustomConfig.formatMessage(
            CustomConfig.notifMeetingStartedBody,
            {'mode': active.silenceMode.label},
          ),
          type: ActivityType.meeting,
          statusLabel: active.silenceMode.label.toUpperCase(),
        );
        notifyListeners();
      }
    } else {
      if (_currentlyActiveMeetingId != null) {
        await RuleEngineService().removeRule(_currentlyActiveMeetingId!);
        _currentlyActiveMeetingId = null;
        await _activityService.logActivity(
          title: CustomConfig.notifMeetingEndedTitle,
          subtitle: CustomConfig.notifMeetingEndedBody,
          type: ActivityType.meeting,
          statusLabel: 'CONCLUDED',
        );
        notifyListeners();
      }
    }
  }

  Future<void> _persist() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final jsonStr = jsonEncode(_meetings.map((e) => e.toJson()).toList());
      await prefs.setString(_prefsKey, jsonStr);
      await prefs.setBool(_syncKey, _calendarSyncEnabled);
      await prefs.setInt(_bufferKey, _bufferMinutes);
      await prefs.setString(_modeKey, _defaultSilenceMode.name);
      await prefs.setBool(_onlyBusyKey, _onlyBusyEvents);
    } catch (e) {
      debugPrint('Error saving meetings: $e');
    }
  }

  Future<void> addMeeting(MeetingEventItem item) async {
    _meetings.insert(0, item);
    notifyListeners();
    await _persist();
    await _activityService.logActivity(
      title: 'Meeting Scheduled: ${item.title}',
      subtitle: '${item.formattedDate} at ${item.formattedTime}',
      type: ActivityType.meeting,
      statusLabel: 'SCHEDULED',
    );
    _checkAndApplyActiveMeeting();
  }

  Future<void> updateMeeting(MeetingEventItem item) async {
    final idx = _meetings.indexWhere((m) => m.id == item.id);
    if (idx != -1) {
      _meetings[idx] = item;
      notifyListeners();
      await _persist();
      _checkAndApplyActiveMeeting();
    }
  }

  Future<void> deleteMeeting(String id) async {
    final item = _meetings.firstWhere((m) => m.id == id, orElse: () => _meetings.first);
    final wasActive = _currentlyActiveMeetingId == id;
    _meetings.removeWhere((m) => m.id == id);
    if (wasActive) {
      _currentlyActiveMeetingId = null;
      await RuleEngineService().removeRule(id);
    }
    notifyListeners();
    await _persist();
    await _activityService.logActivity(
      title: 'Meeting Removed: ${item.title}',
      subtitle: 'Calendar quiet zone removed.',
      type: ActivityType.meeting,
      statusLabel: 'DELETED',
    );
  }

  Future<int> syncDeviceCalendar() async {
    final granted = await _soundService.isCalendarPermissionGranted();
    if (!granted) {
      final req = await _soundService.requestCalendarPermission();
      if (!req) return 0;
    }

    final rawEvents = await _soundService.getDeviceCalendarEvents();
    if (rawEvents.isEmpty) return 0;

    int addedCount = 0;
    for (final raw in rawEvents) {
      final id = 'cal_${raw['id']}';
      final title = raw['title']?.toString() ?? 'Event';
      final startMs = (raw['startTime'] as num?)?.toInt() ?? 0;
      final endMs = (raw['endTime'] as num?)?.toInt() ?? (startMs + 3600000);
      final location = raw['location']?.toString() ?? 'Calendar Event';
      final isBusy = raw['isBusy'] == true;

      if (_onlyBusyEvents && !isBusy) continue;

      final start = DateTime.fromMillisecondsSinceEpoch(startMs);
      final end = DateTime.fromMillisecondsSinceEpoch(endMs);

      final existingIndex = _meetings.indexWhere((m) => m.id == id);
      if (existingIndex >= 0) {
        _meetings[existingIndex] = _meetings[existingIndex].copyWith(
          title: title,
          location: location.isEmpty ? 'Calendar Event' : location,
          startTime: start,
          endTime: end,
          isBusy: isBusy,
        );
      } else {
        _meetings.insert(
          0,
          MeetingEventItem(
            id: id,
            title: title,
            calendarName: 'Android Calendar',
            location: location.isEmpty ? 'Device Event' : location,
            startTime: start,
            endTime: end,
            isBusy: isBusy,
            isEnabled: true,
            silenceMode: _defaultSilenceMode,
          ),
        );
        addedCount++;
      }
    }

    notifyListeners();
    await _persist();
    await _checkAndApplyActiveMeeting();
    return addedCount;
  }


  Future<void> toggleMeeting(String id, bool enabled) async {
    final idx = _meetings.indexWhere((m) => m.id == id);
    if (idx != -1) {
      _meetings[idx] = _meetings[idx].copyWith(isEnabled: enabled);
      notifyListeners();
      await _persist();
      await _activityService.logActivity(
        title: '${enabled ? "Enabled" : "Paused"} Meeting: ${_meetings[idx].title}',
        subtitle: enabled ? 'Auto-silence enabled.' : 'Auto-silence paused for event.',
        type: ActivityType.meeting,
        statusLabel: enabled ? 'ACTIVE' : 'PAUSED',
      );
      _checkAndApplyActiveMeeting();
    }
  }

  void setCalendarSyncEnabled(bool enabled) {
    _calendarSyncEnabled = enabled;
    notifyListeners();
    _persist();
    _checkAndApplyActiveMeeting();
  }

  void setBufferMinutes(int minutes) {
    _bufferMinutes = minutes;
    notifyListeners();
    _persist();
    _checkAndApplyActiveMeeting();
  }

  void setDefaultSilenceMode(SilenceMode mode) {
    _defaultSilenceMode = mode;
    notifyListeners();
    _persist();
  }

  void setOnlyBusyEvents(bool onlyBusy) {
    _onlyBusyEvents = onlyBusy;
    notifyListeners();
    _persist();
  }

  /// Instant manual simulation: marks meeting as happening right now for testing
  Future<void> simulateMeetingNow(String id) async {
    final idx = _meetings.indexWhere((m) => m.id == id);
    if (idx == -1) return;

    final now = DateTime.now();
    final updated = _meetings[idx].copyWith(
      startTime: now.subtract(const Duration(minutes: 1)),
      endTime: now.add(const Duration(minutes: 30)),
      isEnabled: true,
    );
    _meetings[idx] = updated;
    notifyListeners();
    await _persist();
    await _checkAndApplyActiveMeeting();
  }

  @override
  void dispose() {
    _activeMeetingCheckerTimer?.cancel();
    super.dispose();
  }
}
