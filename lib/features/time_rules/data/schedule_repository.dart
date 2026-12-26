import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../core/services/activity_service.dart';
import '../../../core/services/sound_scheduler_service.dart';
import '../../../custom_config.dart';
import '../../rules/data/rule_engine_service.dart';
import '../../rules/domain/models/active_rule.dart';
import '../domain/models/time_schedule.dart';

class ScheduleRepository extends ChangeNotifier {
  static const String _prefsKey = 'silencesync_user_schedules';
  static final ScheduleRepository _instance = ScheduleRepository._internal();
  factory ScheduleRepository({SoundSchedulerService? service}) => _instance;

  final SoundSchedulerService _service;
  
  List<TimeSchedule> _schedules = [];
  bool _isDndGranted = true;
  bool _isLoading = true;
  NativeScheduleState _nativeState = NativeScheduleState.fallback();
  BackgroundReliabilityStatus _reliabilityStatus = BackgroundReliabilityStatus.fallback();

  ScheduleRepository._internal({SoundSchedulerService? service})
      : _service = service ?? SoundSchedulerService();

  List<TimeSchedule> get schedules => List.unmodifiable(_schedules);
  bool get isDndGranted => _isDndGranted;
  bool get isLoading => _isLoading;
  NativeScheduleState get nativeState => _nativeState;
  BackgroundReliabilityStatus get reliabilityStatus => _reliabilityStatus;

  bool get isBatteryOptimizationIgnored => _reliabilityStatus.isBatteryOptimizationIgnored;
  bool get canScheduleExactAlarms => _reliabilityStatus.canScheduleExactAlarms;
  bool get hasNotificationPermission => _reliabilityStatus.hasNotificationPermission;
  bool get hasLocationPermission => _reliabilityStatus.hasLocationPermission;
  bool get isBackgroundServiceRunning => _reliabilityStatus.isBackgroundServiceRunning;
  bool get isBackgroundServiceEnabled => _reliabilityStatus.isBackgroundServiceEnabled;
  bool get isFullyConfiguredForBackground => _reliabilityStatus.isFullyConfigured;

  TimeSchedule? get activeSchedule {
    for (final s in _schedules) {
      if (s.isEnabled && s.isCurrentlyActive()) {
        return s;
      }
    }
    return null;
  }

  Future<void> initialize() async {
    _isLoading = true;
    notifyListeners();

    await _loadFromStorage();
    await refreshState();

    _isLoading = false;
    notifyListeners();
  }

  Future<void> refreshState() async {
    final oldActiveId = _nativeState.activeId;
    _isDndGranted = await _service.isDndAccessGranted();
    _nativeState = await _service.getActiveScheduleState();
    _reliabilityStatus = await _service.getBackgroundReliabilityStatus();

    // Log routine trigger transitions
    if (_nativeState.activeId != oldActiveId) {
      if (_nativeState.activeId != null && _nativeState.activeId!.isNotEmpty) {
        final title = _nativeState.activeTitle ?? 'Routine';
        await ActivityService.instance.logActivity(
          title: CustomConfig.formatMessage(
            CustomConfig.notifRoutineStartedTitle,
            {'title': title},
          ),
          subtitle: CustomConfig.notifRoutineStartedBody,
          type: ActivityType.schedule,
          statusLabel: 'ACTIVE',
        );
      } else if (oldActiveId != null && oldActiveId.isNotEmpty) {
        await ActivityService.instance.logActivity(
          title: CustomConfig.notifRoutineCompletedTitle,
          subtitle: CustomConfig.notifRoutineCompletedBody,
          type: ActivityType.schedule,
          statusLabel: 'RESTORED',
        );
      }
    }

    // Synchronize with Central Smart Rule Engine (Priority Level 5)
    final currentActive = activeSchedule;
    if (currentActive != null) {
      await RuleEngineService().registerRule(
        ActiveRule(
          id: currentActive.id,
          title: currentActive.title,
          source: RuleSource.schedule,
          requestedMode: currentActive.mode,
          priority: RuleSource.schedule.defaultPriority,
          activatedAt: DateTime.now(),
          details: '${currentActive.formattedTimeRange} · ${currentActive.formattedDays}',
        ),
      );
    } else if (oldActiveId != null) {
      await RuleEngineService().removeRule(oldActiveId);
    }

    notifyListeners();
  }

  Future<void> syncNow() async {
    await _service.syncSchedules(_schedules);
    await refreshState();
  }

  Future<void> duplicateSchedule(String id) async {
    final index = _schedules.indexWhere((s) => s.id == id);
    if (index != -1) {
      final original = _schedules[index];
      final duplicate = original.copyWith(
        id: 'routine_${DateTime.now().millisecondsSinceEpoch}',
        title: '${original.title} (Copy)',
        createdAt: DateTime.now(),
      );
      _schedules.insert(index + 1, duplicate);
      notifyListeners();
      await _persist();
      await ActivityService.instance.logActivity(
        title: 'Routine Duplicated: ${duplicate.title}',
        subtitle: '${duplicate.formattedTimeRange} (${duplicate.mode.label} mode)',
        type: ActivityType.schedule,
        statusLabel: 'DUPLICATED',
      );
    }
  }

  Future<void> _loadFromStorage() async {
    final prefs = await SharedPreferences.getInstance();
    final jsonStr = prefs.getString(_prefsKey);

    if (jsonStr != null && jsonStr.isNotEmpty) {
      try {
        final List<dynamic> list = jsonDecode(jsonStr);
        _schedules = list.map((e) => TimeSchedule.fromJson(e as Map<String, dynamic>)).toList();
        // Ensure only one sample schedule is shown by pruning legacy sample routine_sleep
        if (_schedules.any((s) => s.id == 'routine_sleep')) {
          _schedules.removeWhere((s) => s.id == 'routine_sleep');
          await _persist();
        }
        // Ensure sample schedule routine_focus defaults to OFF
        final sampleIdx = _schedules.indexWhere((s) => s.id == 'routine_focus');
        final sampleMigrated = prefs.getBool('silencesync_sample_schedule_off_migrated_v3') ?? false;
        if (sampleIdx != -1 && !sampleMigrated) {
          _schedules[sampleIdx] = _schedules[sampleIdx].copyWith(isEnabled: false);
          await prefs.setBool('silencesync_sample_schedule_off_migrated_v3', true);
          await _persist();
        }
      } catch (e) {
        debugPrint('Error parsing stored schedules: $e');
        _schedules = _defaultSchedules();
      }
    } else {
      _schedules = _defaultSchedules();
      await _persist();
    }
    await _service.syncSchedules(_schedules);
  }

  List<TimeSchedule> _defaultSchedules() {
    return [
      TimeSchedule(
        id: 'routine_focus',
        title: 'Focus time',
        startHour: 9,
        startMinute: 0,
        endHour: 17,
        endMinute: 0,
        repeatDays: const [1, 2, 3, 4, 5], // Mon - Fri
        mode: SilenceMode.silent,
        isEnabled: false,
        iconCode: 1, // Work icon
        createdAt: DateTime.now().subtract(const Duration(days: 2)),
      ),
    ];
  }

  Future<void> _persist() async {
    final prefs = await SharedPreferences.getInstance();
    final jsonStr = jsonEncode(_schedules.map((s) => s.toJson()).toList());
    await prefs.setString(_prefsKey, jsonStr);
    await _service.syncSchedules(_schedules);
    await refreshState();
  }

  Future<void> addSchedule(TimeSchedule schedule) async {
    _schedules.add(schedule);
    notifyListeners();
    await _persist();
    await ActivityService.instance.logActivity(
      title: 'Routine Created: ${schedule.title}',
      subtitle: '${schedule.formattedTimeRange} (${schedule.mode.label} mode)',
      type: ActivityType.schedule,
      statusLabel: 'CREATED',
    );
  }

  Future<void> updateSchedule(TimeSchedule schedule) async {
    final index = _schedules.indexWhere((s) => s.id == schedule.id);
    if (index != -1) {
      _schedules[index] = schedule;
      notifyListeners();
      await _persist();
      await ActivityService.instance.logActivity(
        title: 'Routine Updated: ${schedule.title}',
        subtitle: '${schedule.formattedTimeRange} (${schedule.formattedDays})',
        type: ActivityType.schedule,
        statusLabel: 'UPDATED',
      );
    }
  }

  Future<void> toggleSchedule(String id, bool isEnabled) async {
    final index = _schedules.indexWhere((s) => s.id == id);
    if (index != -1) {
      final schedule = _schedules[index];
      _schedules[index] = schedule.copyWith(isEnabled: isEnabled);
      notifyListeners();
      await _persist();

      await ActivityService.instance.logActivity(
        title: '${isEnabled ? "Enabled" : "Paused"} Routine: ${schedule.title}',
        subtitle: isEnabled ? 'Automated quiet routine is now active.' : 'Schedule paused.',
        type: ActivityType.schedule,
        statusLabel: isEnabled ? 'ENABLED' : 'PAUSED',
      );

      // Tell RuleEngine to remove or re-evaluate instead of blindly unmuting
      if (!isEnabled) {
        await RuleEngineService().removeRule(id);
      }
      await refreshState();
    }
  }

  Future<void> deleteSchedule(String id) async {
    final target = _schedules.firstWhere(
      (s) => s.id == id,
      orElse: () => TimeSchedule(
        id: id,
        title: 'Routine',
        startHour: 0,
        startMinute: 0,
        endHour: 0,
        endMinute: 0,
        repeatDays: const [],
        mode: SilenceMode.silent,
        isEnabled: false,
        createdAt: DateTime.now(),
      ),
    );
    _schedules.removeWhere((s) => s.id == id);
    notifyListeners();
    await _persist();

    await ActivityService.instance.logActivity(
      title: 'Routine Deleted: ${target.title}',
      subtitle: 'Schedule removed from automated quiet times.',
      type: ActivityType.schedule,
      statusLabel: 'DELETED',
    );

    await RuleEngineService().removeRule(id);
    await refreshState();
  }

  Future<void> requestDndAccess() async {
    await _service.requestDndAccess();
    await Future.delayed(const Duration(milliseconds: 500));
    await refreshState();
  }

  Future<void> toggleBackgroundService(bool enabled) async {
    await _service.setBackgroundServiceEnabled(enabled);
    await refreshState();
  }

  Future<void> requestIgnoreBatteryOptimizations() async {
    await _service.requestIgnoreBatteryOptimizations();
    await Future.delayed(const Duration(milliseconds: 500));
    await refreshState();
  }

  Future<void> requestExactAlarmPermission() async {
    await _service.requestExactAlarmPermission();
    await Future.delayed(const Duration(milliseconds: 500));
    await refreshState();
  }

  Future<void> requestNotificationPermission() async {
    await _service.requestNotificationPermission();
    await Future.delayed(const Duration(milliseconds: 500));
    await refreshState();
  }

  Future<void> requestLocationPermission() async {
    await _service.requestLocationPermission();
    await Future.delayed(const Duration(milliseconds: 500));
    await refreshState();
  }

  Future<void> openAppDetailsSettings() async {
    await _service.openAppDetailsSettings();
  }

  Future<void> checkAndApplyScheduleNow() async {
    await _service.checkAndApplyScheduleNow();
    await refreshState();
    await ActivityService.instance.logActivity(
      title: 'Schedules Synchronized',
      subtitle: 'Background scheduler verified alarms against phone ringer.',
      type: ActivityType.schedule,
      statusLabel: 'SYNCED',
    );
  }

  Future<void> restoreSoundNow() async {
    await RuleEngineService().setManualOverride(
      SilenceMode.normal,
      reason: 'Manual Normal Profile',
    );
    await _service.restoreSound();
    await refreshState();
    await ActivityService.instance.logActivity(
      title: CustomConfig.notifSoundRestoredTitle,
      subtitle: CustomConfig.notifSoundRestoredBody,
      type: ActivityType.sound,
      statusLabel: 'NORMAL',
    );
  }

  Future<void> testSilenceMode(SilenceMode mode) async {
    await RuleEngineService().setManualOverride(
      mode,
      reason: 'Manual ${mode.label} Profile',
    );
    await _service.setRingerMode(mode);
    await refreshState();
    await ActivityService.instance.logActivity(
      title: CustomConfig.formatMessage(
        CustomConfig.notifSoundModeChangedTitle,
        {'mode': mode.label},
      ),
      subtitle: CustomConfig.formatMessage(
        CustomConfig.notifSoundModeChangedBody,
        {'mode': mode.label},
      ),
      type: ActivityType.sound,
      statusLabel: mode.label.toUpperCase(),
    );
  }
}
