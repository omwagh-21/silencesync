import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:silencesync/features/contacts/data/contact_rules_repository.dart';
import 'package:silencesync/features/contacts/domain/models/contact_rule.dart';
import 'package:silencesync/features/time_rules/domain/models/time_schedule.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('ContactRulesRepository & ContactRule Unit Tests', () {
    test('ContactRule isCurrentlyActive evaluates all-day and specific time ranges correctly', () {
      final allDayRule = ContactRule(
        id: 'rule_1',
        contactName: 'Manager',
        phoneNumber: '9876543210',
        soundMode: SilenceMode.vibrate,
        activeDays: const [1, 2, 3, 4, 5],
        isAllDay: true,
      );

      // Wednesday 2 PM (weekday 3) -> should be active
      expect(allDayRule.isCurrentlyActive(DateTime(2026, 10, 14, 14, 0)), isTrue);
      // Sunday 2 PM (weekday 7) -> should be inactive
      expect(allDayRule.isCurrentlyActive(DateTime(2026, 10, 18, 14, 0)), isFalse);

      final timedRule = ContactRule(
        id: 'rule_2',
        contactName: 'Study Partner',
        phoneNumber: '9123456789',
        soundMode: SilenceMode.silent,
        activeDays: const [1, 2, 3, 4, 5],
        isAllDay: false,
        startHour: 9,
        startMinute: 0,
        endHour: 17,
        endMinute: 0,
      );

      // Wednesday 10:30 AM -> active
      expect(timedRule.isCurrentlyActive(DateTime(2026, 10, 14, 10, 30)), isTrue);
      // Wednesday 8:30 AM -> inactive
      expect(timedRule.isCurrentlyActive(DateTime(2026, 10, 14, 8, 30)), isFalse);
      // Wednesday 6:00 PM -> inactive
      expect(timedRule.isCurrentlyActive(DateTime(2026, 10, 14, 18, 0)), isFalse);
    });

    test('ContactRulesRepository starts empty and adds, matches, and removes rules', () async {
      final repo = ContactRulesRepository();
      await repo.initialize();
      expect(repo.rules, isEmpty);

      final newRule = ContactRule(
        id: 'c_boss',
        contactName: 'Office Boss',
        phoneNumber: '+91 99887-76655',
        soundMode: SilenceMode.normal,
        activeDays: const [],
        isAllDay: true,
      );

      await repo.addRule(newRule);
      expect(repo.rules.any((r) => r.id == 'c_boss'), isTrue);

      // Match phone number with spaces and dashes
      final match = repo.findMatchingRule('+91 (99887) 76655');
      expect(match, isNotNull);
      expect(match?.contactName, equals('Office Boss'));

      // Toggle rule off
      await repo.toggleRule('c_boss', false);
      expect(repo.rules.firstWhere((r) => r.id == 'c_boss').isEnabled, isFalse);

      // Delete rule
      await repo.deleteRule('c_boss');
      expect(repo.rules.any((r) => r.id == 'c_boss'), isFalse);
    });

    test('ContactRule JSON roundtrip serialization works', () {
      final original = ContactRule(
        id: 'c_json_test',
        contactName: 'Alex',
        phoneNumber: '9988776655',
        soundMode: SilenceMode.silent,
        activeDays: const [1, 3, 5],
        isAllDay: false,
        startHour: 14,
        startMinute: 30,
        endHour: 16,
        endMinute: 45,
        isEnabled: true,
      );

      final json = original.toJson();
      final restored = ContactRule.fromJson(json);

      expect(restored.id, equals(original.id));
      expect(restored.contactName, equals(original.contactName));
      expect(restored.phoneNumber, equals(original.phoneNumber));
      expect(restored.soundMode, equals(original.soundMode));
      expect(restored.activeDays, equals(original.activeDays));
      expect(restored.isAllDay, isFalse);
      expect(restored.startHour, equals(14));
      expect(restored.startMinute, equals(30));
      expect(restored.endHour, equals(16));
      expect(restored.endMinute, equals(45));
    });
  });
}
