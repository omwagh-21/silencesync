import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:silencesync/features/rules/data/rule_engine_service.dart';
import 'package:silencesync/features/rules/domain/models/active_rule.dart';
import 'package:silencesync/features/time_rules/domain/models/time_schedule.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await RuleEngineService().clearAllRules();
  });

  group('RuleEngineService Unit Tests', () {
    test('Empty engine defaults to Normal mode and null winning rule', () async {
      final engine = RuleEngineService();
      await engine.initialize();
      await engine.clearManualOverride();
      await engine.clearEmergencyOverride();
      await engine.syncCategoryRules(RuleSource.schedule, []);
      await engine.syncCategoryRules(RuleSource.geofence, []);
      await engine.syncCategoryRules(RuleSource.meeting, []);

      final decision = await engine.evaluateRules();
      expect(decision.winningRule, isNull);
      expect(decision.appliedMode, equals(SilenceMode.normal));
      expect(decision.activeStack, isEmpty);
    });

    test('Routine (Priority 5) silences phone when active', () async {
      final engine = RuleEngineService();
      await engine.initialize();

      final routineRule = ActiveRule(
        id: 'routine_1',
        title: 'Class Routine',
        source: RuleSource.schedule,
        requestedMode: SilenceMode.silent,
        priority: RuleSource.schedule.defaultPriority, // 5
        activatedAt: DateTime.now(),
      );

      await engine.registerRule(routineRule);
      expect(engine.winningRule?.id, equals('routine_1'));
      expect(engine.currentEffectiveMode, equals(SilenceMode.silent));
    });

    test('Geofence (Priority 4) overrides Routine (Priority 5)', () async {
      final engine = RuleEngineService();
      await engine.initialize();

      final routineRule = ActiveRule(
        id: 'routine_1',
        title: 'Work Routine',
        source: RuleSource.schedule,
        requestedMode: SilenceMode.vibrate,
        priority: 5,
        activatedAt: DateTime.now(),
      );

      final geofenceRule = ActiveRule(
        id: 'geo_library',
        title: 'Library Campus',
        source: RuleSource.geofence,
        requestedMode: SilenceMode.silent,
        priority: 4,
        activatedAt: DateTime.now(),
      );

      await engine.registerRule(routineRule);
      await engine.registerRule(geofenceRule);

      // Priority 4 should win over Priority 5
      expect(engine.winningRule?.id, equals('geo_library'));
      expect(engine.currentEffectiveMode, equals(SilenceMode.silent));
    });

    test('Meeting (Priority 3) overrides Geofence (Priority 4) and Routine (Priority 5)', () async {
      final engine = RuleEngineService();
      await engine.initialize();

      final routineRule = ActiveRule(
        id: 'routine_1',
        title: 'Work Routine',
        source: RuleSource.schedule,
        requestedMode: SilenceMode.vibrate,
        priority: 5,
        activatedAt: DateTime.now(),
      );

      final geofenceRule = ActiveRule(
        id: 'geo_1',
        title: 'Office Geofence',
        source: RuleSource.geofence,
        requestedMode: SilenceMode.vibrate,
        priority: 4,
        activatedAt: DateTime.now(),
      );

      final meetingRule = ActiveRule(
        id: 'meet_exec',
        title: 'Executive Sync',
        source: RuleSource.meeting,
        requestedMode: SilenceMode.silent,
        priority: 3,
        activatedAt: DateTime.now(),
      );

      await engine.registerRule(routineRule);
      await engine.registerRule(geofenceRule);
      await engine.registerRule(meetingRule);

      // Meeting Priority 3 wins
      expect(engine.winningRule?.id, equals('meet_exec'));
      expect(engine.currentEffectiveMode, equals(SilenceMode.silent));
    });

    test('Manual Override (Priority 2) overrides Meeting, Geofence, and Routine', () async {
      final engine = RuleEngineService();
      await engine.initialize();

      final meetingRule = ActiveRule(
        id: 'meet_exec',
        title: 'Executive Sync',
        source: RuleSource.meeting,
        requestedMode: SilenceMode.silent,
        priority: 3,
        activatedAt: DateTime.now(),
      );
      await engine.registerRule(meetingRule);

      // Set manual override to Normal
      await engine.setManualOverride(SilenceMode.normal, reason: 'Quick Call Override');

      expect(engine.winningRule?.source, equals(RuleSource.manualOverride));
      expect(engine.currentEffectiveMode, equals(SilenceMode.normal));

      // Clear manual override -> Meeting takes back control
      await engine.clearManualOverride();
      expect(engine.winningRule?.id, equals('meet_exec'));
      expect(engine.currentEffectiveMode, equals(SilenceMode.silent));
    });

    test('Emergency / VIP Call (Priority 1) overrides all active rules and manual overrides', () async {
      final engine = RuleEngineService();
      await engine.initialize();

      final meetingRule = ActiveRule(
        id: 'meet_exec',
        title: 'Executive Sync',
        source: RuleSource.meeting,
        requestedMode: SilenceMode.silent,
        priority: 3,
        activatedAt: DateTime.now(),
      );
      await engine.registerRule(meetingRule);
      await engine.setManualOverride(SilenceMode.silent);

      // Emergency call occurs
      await engine.triggerEmergencyOverride(
        callerName: 'Mom',
        reason: 'VIP Whitelist Bypass',
        requestedMode: SilenceMode.normal,
      );

      expect(engine.winningRule?.source, equals(RuleSource.emergencyCall));
      expect(engine.currentEffectiveMode, equals(SilenceMode.normal));

      // Once emergency concludes, manual override or meeting resumes
      await engine.clearEmergencyOverride();
      expect(engine.winningRule?.source, equals(RuleSource.manualOverride));
    });

    test('Conflict resolution at equal priority picks more restrictive profile', () async {
      final engine = RuleEngineService();
      await engine.initialize();
      await engine.clearManualOverride();
      await engine.clearEmergencyOverride();
      await engine.removeRule('geo_1');
      await engine.removeRule('geo_2');

      final geofenceVibrate = ActiveRule(
        id: 'geo_vibrate',
        title: 'Park Geofence',
        source: RuleSource.geofence,
        requestedMode: SilenceMode.vibrate,
        priority: 4,
        activatedAt: DateTime.now(),
      );

      final geofenceSilent = ActiveRule(
        id: 'geo_silent',
        title: 'Hospital Geofence',
        source: RuleSource.geofence,
        requestedMode: SilenceMode.silent,
        priority: 4,
        activatedAt: DateTime.now(),
      );

      await engine.registerRule(geofenceVibrate);
      await engine.registerRule(geofenceSilent);

      // Both priority 4, but silent is more restrictive than vibrate -> silent wins
      expect(engine.winningRule?.requestedMode, equals(SilenceMode.silent));
    });

    test('Removing an active rule recalculates next highest rule without unmuting blindly', () async {
      final engine = RuleEngineService();
      await engine.initialize();
      await engine.clearManualOverride();
      await engine.clearEmergencyOverride();

      final routine = ActiveRule(
        id: 'class_routine',
        title: 'Afternoon Lecture',
        source: RuleSource.schedule,
        requestedMode: SilenceMode.vibrate,
        priority: 5,
        activatedAt: DateTime.now(),
      );

      final geofence = ActiveRule(
        id: 'library_geo',
        title: 'Library',
        source: RuleSource.geofence,
        requestedMode: SilenceMode.silent,
        priority: 4,
        activatedAt: DateTime.now(),
      );

      await engine.registerRule(routine);
      await engine.registerRule(geofence);

      // Library is winning with silent
      expect(engine.winningRule?.id, equals('library_geo'));
      expect(engine.currentEffectiveMode, equals(SilenceMode.silent));

      // User leaves library -> geofence removed
      await engine.removeRule('library_geo');

      // Phone must NOT restore Normal; it must step down to lecture routine (Vibrate)!
      expect(engine.winningRule?.id, equals('class_routine'));
      expect(engine.currentEffectiveMode, equals(SilenceMode.vibrate));

      // User lecture ends -> routine removed -> now restores Normal
      await engine.removeRule('class_routine');
      expect(engine.winningRule, isNull);
      expect(engine.currentEffectiveMode, equals(SilenceMode.normal));
    });

    test('ActiveRule JSON serialization and deserialization', () {
      final rule = ActiveRule(
        id: 'rule_100',
        title: 'Deep Focus Session',
        source: RuleSource.meeting,
        requestedMode: SilenceMode.silent,
        priority: 3,
        activatedAt: DateTime(2026, 10, 18, 10, 0),
        expiresAt: DateTime(2026, 10, 18, 11, 0),
        details: '10:00 AM - 11:00 AM',
      );

      final json = rule.toJson();
      final restored = ActiveRule.fromJson(json);

      expect(restored.id, equals(rule.id));
      expect(restored.title, equals(rule.title));
      expect(restored.source, equals(rule.source));
      expect(restored.requestedMode, equals(rule.requestedMode));
      expect(restored.priority, equals(rule.priority));
      expect(restored.details, equals(rule.details));
      expect(restored.isExpired, isTrue); // In year 2026, current time is after 11:00 AM
    });
  });
}
