import 'package:flutter_test/flutter_test.dart';
import 'package:silencesync/features/time_rules/domain/models/time_schedule.dart';

void main() {
  group('TimeSchedule Logic Tests', () {
    test('same-day schedule correctly identifies active and inactive times', () {
      final schedule = TimeSchedule(
        id: 'test_work',
        title: 'Work Focus',
        startHour: 9,
        startMinute: 0,
        endHour: 17,
        endMinute: 0,
        repeatDays: const [1, 2, 3, 4, 5], // Monday - Friday
        mode: SilenceMode.silent,
        isEnabled: true,
        createdAt: DateTime.now(),
      );

      // Wednesday 10:30 AM (Weekday 3) -> should be active
      final activeTime = DateTime(2026, 10, 14, 10, 30);
      expect(schedule.isCurrentlyActive(activeTime), isTrue);

      // Wednesday 8:59 AM -> should be inactive
      final beforeTime = DateTime(2026, 10, 14, 8, 59);
      expect(schedule.isCurrentlyActive(beforeTime), isFalse);

      // Wednesday 5:01 PM -> should be inactive
      final afterTime = DateTime(2026, 10, 14, 17, 1);
      expect(schedule.isCurrentlyActive(afterTime), isFalse);

      // Saturday 12:00 PM (Weekday 6) -> not in repeat days -> inactive
      final weekendTime = DateTime(2026, 10, 17, 12, 0);
      expect(schedule.isCurrentlyActive(weekendTime), isFalse);
    });

    test('overnight schedule crossing midnight correctly identifies active times', () {
      final schedule = TimeSchedule(
        id: 'test_sleep',
        title: 'Deep Sleep',
        startHour: 22,
        startMinute: 0,
        endHour: 7,
        endMinute: 0,
        repeatDays: const [1, 2, 3, 4, 5, 6, 7], // Every day
        mode: SilenceMode.dnd,
        isEnabled: true,
        createdAt: DateTime.now(),
      );

      expect(schedule.crossesMidnight, isTrue);

      // 11:30 PM (23:30) -> should be active
      final nightTime = DateTime(2026, 10, 14, 23, 30);
      expect(schedule.isCurrentlyActive(nightTime), isTrue);

      // 3:15 AM -> should be active
      final earlyMorningTime = DateTime(2026, 10, 15, 3, 15);
      expect(schedule.isCurrentlyActive(earlyMorningTime), isTrue);

      // 7:05 AM -> should be inactive
      final afterMorning = DateTime(2026, 10, 15, 7, 5);
      expect(schedule.isCurrentlyActive(afterMorning), isFalse);

      // 2:00 PM -> should be inactive
      final afternoon = DateTime(2026, 10, 15, 14, 0);
      expect(schedule.isCurrentlyActive(afternoon), isFalse);
    });

    test('json serialization roundtrip works accurately', () {
      final original = TimeSchedule(
        id: 'custom_123',
        title: 'Gym Silence',
        startHour: 6,
        startMinute: 30,
        endHour: 8,
        endMinute: 0,
        repeatDays: const [1, 3, 5],
        mode: SilenceMode.vibrate,
        isEnabled: true,
        iconCode: 4,
        createdAt: DateTime(2026, 10, 14, 12, 0),
      );

      final json = original.toJson();
      final restored = TimeSchedule.fromJson(json);

      expect(restored.id, equals(original.id));
      expect(restored.title, equals(original.title));
      expect(restored.startHour, equals(original.startHour));
      expect(restored.startMinute, equals(original.startMinute));
      expect(restored.endHour, equals(original.endHour));
      expect(restored.endMinute, equals(original.endMinute));
      expect(restored.repeatDays, equals(original.repeatDays));
      expect(restored.mode, equals(SilenceMode.vibrate));
      expect(restored.isEnabled, isTrue);
      expect(restored.iconCode, equals(4));
    });
  });
}
