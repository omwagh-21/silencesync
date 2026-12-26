import 'dart:async';
import 'dart:convert';
import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../core/services/activity_service.dart';
import '../../../core/services/sound_scheduler_service.dart';
import '../../../core/utils/json_utils.dart';
import '../../../core/utils/runtime_utils.dart';
import '../../time_rules/domain/models/time_schedule.dart';
import '../domain/models/active_rule.dart';

class RuleEngineDecision {
  final ActiveRule? winningRule;
  final SilenceMode appliedMode;
  final List<ActiveRule> activeStack;
  final String rationale;
  final DateTime timestamp;

  const RuleEngineDecision({
    this.winningRule,
    required this.appliedMode,
    required this.activeStack,
    required this.rationale,
    required this.timestamp,
  });
}

class RuleEngineService extends ChangeNotifier {
  static const String _prefsKey = 'silencesync_rule_engine_state';
  static final RuleEngineService _instance = RuleEngineService._internal();
  factory RuleEngineService() => _instance;
  RuleEngineService._internal();

  final SoundSchedulerService _soundService = SoundSchedulerService();
  final ActivityService _activityService = ActivityService();

  final Map<String, ActiveRule> _activeRules = {};
  ActiveRule? _manualOverride;
  ActiveRule? _emergencyOverride;
  RuleEngineDecision? _lastDecision;
  final List<RuleEngineDecision> _decisionHistory = [];
  Timer? _expirationTimer;
  bool _isInitialized = false;
  bool _appInForeground = true;

  List<ActiveRule> get activeRules => List.unmodifiable(_activeRules.values);
  ActiveRule? get manualOverride => _manualOverride;
  ActiveRule? get emergencyOverride => _emergencyOverride;
  RuleEngineDecision? get lastDecision => _lastDecision;
  List<RuleEngineDecision> get decisionHistory => List.unmodifiable(_decisionHistory);

  ActiveRule? get winningRule => _lastDecision?.winningRule;
  SilenceMode get currentEffectiveMode => _lastDecision?.appliedMode ?? SilenceMode.normal;

  Future<void> initialize() async {
    if (_isInitialized) return;
    _isInitialized = true;

    try {
      final prefs = await SharedPreferences.getInstance();
      final savedStr = prefs.getString(_prefsKey);
      if (savedStr != null && savedStr.isNotEmpty) {
        final Map<String, dynamic> data = await decodeJsonAsync(savedStr) as Map<String, dynamic>;
        final list = (data['rules'] as List<dynamic>?) ?? [];
        for (final item in list) {
          final rule = ActiveRule.fromJson(item as Map<String, dynamic>);
          if (!rule.isExpired) {
            _activeRules[rule.id] = rule;
          }
        }
        if (data['manualOverride'] != null) {
          final manual = ActiveRule.fromJson(data['manualOverride'] as Map<String, dynamic>);
          if (!manual.isExpired) {
            _manualOverride = manual;
          }
        }
      }
    } catch (e) {
      debugPrint('Error restoring RuleEngine state: $e');
    }

    // Start periodic check for expired rules (e.g. temporary overrides)
    _startExpirationTimer();

    await evaluateRules(silent: true);
  }

  void setAppInForeground(bool inForeground) {
    if (_appInForeground == inForeground) return;
    _appInForeground = inForeground;
    _startExpirationTimer();
    if (inForeground) {
      _cleanupExpiredRules();
    }
  }

  void _startExpirationTimer() {
    _expirationTimer?.cancel();
    _expirationTimer = null;
    if (!isFlutterTestEnvironment && _appInForeground) {
      _expirationTimer = Timer.periodic(const Duration(seconds: 5), (_) => _cleanupExpiredRules());
    }
  }

  void _cleanupExpiredRules() {
    bool changed = false;

    if (_emergencyOverride != null && _emergencyOverride!.isExpired) {
      _emergencyOverride = null;
      changed = true;
    }

    if (_manualOverride != null && _manualOverride!.isExpired) {
      _manualOverride = null;
      changed = true;
    }

    final expiredKeys = <String>[];
    for (final entry in _activeRules.entries) {
      if (entry.value.isExpired) {
        expiredKeys.add(entry.key);
      }
    }
    if (expiredKeys.isNotEmpty) {
      for (final k in expiredKeys) {
        _activeRules.remove(k);
      }
      changed = true;
    }

    if (changed) {
      evaluateRules();
    }
  }

  /// Registers or updates an active rule in the central engine.
  Future<void> registerRule(ActiveRule rule) async {
    _activeRules[rule.id] = rule;
    await evaluateRules();
  }

  /// Removes an active rule (e.g. routine finished, geofence exited, meeting ended).
  Future<void> removeRule(String ruleId) async {
    if (_activeRules.containsKey(ruleId)) {
      _activeRules.remove(ruleId);
      await evaluateRules();
    }
  }

  /// Sets an explicit manual override with an optional expiration duration.
  Future<void> setManualOverride(
    SilenceMode mode, {
    Duration? duration,
    String reason = 'Manual Quick Override',
  }) async {
    _manualOverride = ActiveRule(
      id: 'manual_override_${DateTime.now().millisecondsSinceEpoch}',
      title: reason,
      source: RuleSource.manualOverride,
      requestedMode: mode,
      priority: RuleSource.manualOverride.defaultPriority,
      activatedAt: DateTime.now(),
      expiresAt: duration != null ? DateTime.now().add(duration) : null,
      details: duration != null
          ? 'Active for next ${duration.inMinutes} minutes.'
          : 'Permanent until manually restored or cleared.',
    );
    await evaluateRules();
  }

  /// Clears manual override, allowing schedule, geofence, or meeting rules to take back control.
  Future<void> clearManualOverride() async {
    if (_manualOverride != null) {
      _manualOverride = null;
      await evaluateRules();
    }
  }

  /// Triggers Priority 1 Emergency / VIP Call override (e.g. VIP caller or repeat caller).
  Future<void> triggerEmergencyOverride({
    required String callerName,
    required String reason,
    Duration duration = const Duration(minutes: 2),
    SilenceMode requestedMode = SilenceMode.normal,
  }) async {
    _emergencyOverride = ActiveRule(
      id: 'emergency_${DateTime.now().millisecondsSinceEpoch}',
      title: '$callerName ($reason)',
      source: RuleSource.emergencyCall,
      requestedMode: requestedMode,
      priority: RuleSource.emergencyCall.defaultPriority,
      activatedAt: DateTime.now(),
      expiresAt: DateTime.now().add(duration),
      details: 'Emergency override active for ${duration.inMinutes} mins.',
    );

    await evaluateRules();
  }

  /// Clears active emergency override.
  Future<void> clearEmergencyOverride() async {
    if (_emergencyOverride != null) {
      _emergencyOverride = null;
      await evaluateRules();
    }
  }

  /// Clears all rules, overrides, and resets the engine.
  Future<void> clearAllRules() async {
    _activeRules.clear();
    _manualOverride = null;
    _emergencyOverride = null;
    await evaluateRules();
  }

  /// Synchronizes an entire category of rules in bulk.
  Future<void> syncCategoryRules(RuleSource source, List<ActiveRule> rules) async {
    _activeRules.removeWhere((_, r) => r.source == source);
    for (final r in rules) {
      _activeRules[r.id] = r;
    }
    await evaluateRules();
  }

  /// Core Evaluation Function:
  /// Determines the desired sound profile from all currently applicable rules according
  /// to the master priority policy.
  Future<RuleEngineDecision> evaluateRules({bool silent = false}) async {
    // Collect all candidate rules
    final List<ActiveRule> candidates = [];

    if (_emergencyOverride != null && !_emergencyOverride!.isExpired) {
      candidates.add(_emergencyOverride!);
    }

    if (_manualOverride != null && !_manualOverride!.isExpired) {
      candidates.add(_manualOverride!);
    }

    for (final rule in _activeRules.values) {
      if (!rule.isExpired) {
        candidates.add(rule);
      }
    }

    ActiveRule? winning;
    SilenceMode desiredMode = SilenceMode.normal;
    String rationale = 'No active rules or overrides. Normal profile maintained.';

    if (candidates.isNotEmpty) {
      // Sort candidates by priority ascending: 1 (highest) to 5 (lowest).
      // If priority is equal, pick the more restrictive silence mode: SILENT > VIBRATE > NORMAL.
      candidates.sort((a, b) {
        final pComp = a.priority.compareTo(b.priority);
        if (pComp != 0) return pComp;
        return _modeRestrictiveness(b.requestedMode).compareTo(_modeRestrictiveness(a.requestedMode));
      });

      winning = candidates.first;
      desiredMode = winning.requestedMode;

      if (candidates.length == 1) {
        rationale = '${winning.source.displayName} "${winning.title}" active (${desiredMode.label}).';
      } else {
        final others = candidates.skip(1).map((r) => r.title).join(', ');
        rationale = '${winning.source.displayName} "${winning.title}" [Level ${winning.priority}] took precedence over $others.';
      }
    }

    final decision = RuleEngineDecision(
      winningRule: winning,
      appliedMode: desiredMode,
      activeStack: candidates,
      rationale: rationale,
      timestamp: DateTime.now(),
    );

    final previousMode = _lastDecision?.appliedMode;
    final previousWinnerId = _lastDecision?.winningRule?.id;
    _lastDecision = decision;

    _decisionHistory.insert(0, decision);
    if (_decisionHistory.length > 50) {
      _decisionHistory.removeRange(50, _decisionHistory.length);
    }

    await _persist();

    // Check if actual device state needs to be updated
    if (previousMode != desiredMode || previousWinnerId != winning?.id) {
      if (!silent) {
        try {
          if (desiredMode == SilenceMode.normal && winning == null) {
            await _soundService.restoreSound();
          } else {
            await _soundService.setRingerMode(desiredMode);
          }

          await _activityService.logActivity(
            title: winning != null ? 'Smart Rule: ${winning.title}' : 'Device Sound Restored',
            subtitle: rationale,
            type: winning != null ? _mapSourceToActivityType(winning.source) : ActivityType.sound,
            statusLabel: desiredMode.label.toUpperCase(),
          );
        } catch (e) {
          debugPrint('Error applying rule engine sound change: $e');
        }
      }
    }

    notifyListeners();
    return decision;
  }

  static int _modeRestrictiveness(SilenceMode mode) {
    switch (mode) {
      case SilenceMode.dnd:
      case SilenceMode.silent:
        return 3;
      case SilenceMode.vibrate:
        return 2;
      case SilenceMode.normal:
        return 1;
    }
  }

  ActiveRule? get flipRule =>
      _activeRules.values.where((r) => r.source == RuleSource.flipToSilence).firstOrNull;

  Future<void> setFlipToSilence(bool isFaceDown, {SilenceMode mode = SilenceMode.silent}) async {
    const ruleId = 'rule_flip_face_down';
    if (isFaceDown) {
      await registerRule(ActiveRule(
        id: ruleId,
        title: 'Flip to Silence',
        source: RuleSource.flipToSilence,
        requestedMode: mode,
        priority: RuleSource.flipToSilence.defaultPriority,
        activatedAt: DateTime.now(),
        details: 'Device resting face-down on table (${mode.label} active)',
      ));
    } else {
      await removeRule(ruleId);
    }
  }

  static ActivityType _mapSourceToActivityType(RuleSource source) {
    switch (source) {
      case RuleSource.emergencyCall:
        return ActivityType.call;
      case RuleSource.flipToSilence:
        return ActivityType.sound;
      case RuleSource.manualOverride:
        return ActivityType.sound;
      case RuleSource.meeting:
        return ActivityType.meeting;
      case RuleSource.geofence:
        return ActivityType.location;
      case RuleSource.schedule:
        return ActivityType.schedule;
    }
  }

  Future<void> _persist() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final data = {
        'rules': _activeRules.values.map((r) => r.toJson()).toList(),
        'manualOverride': _manualOverride?.toJson(),
      };
      await prefs.setString(_prefsKey, jsonEncode(data));
    } catch (e) {
      debugPrint('Error persisting RuleEngine state: $e');
    }
  }

  @override
  void dispose() {
    _expirationTimer?.cancel();
    super.dispose();
  }
}
