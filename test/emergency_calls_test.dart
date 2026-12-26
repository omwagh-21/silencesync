import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:silencesync/features/calls/data/emergency_calls_repository.dart';
import 'package:silencesync/features/rules/data/rule_engine_service.dart';
import 'package:silencesync/features/time_rules/domain/models/time_schedule.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('EmergencyCallsRepository Unit Tests', () {
    test('normalizePhone formats numbers consistently', () {
      final repo = EmergencyCallsRepository();
      expect(repo.normalizePhone('98765-43210'), equals('9876543210'));
      expect(repo.normalizePhone('(987) 654-3210'), equals('9876543210'));
      expect(repo.normalizePhone('+1 (555) 019-2834'), equals('15550192834'));
      expect(repo.normalizePhone('9876543210'), equals('9876543210'));
    });

    test('VIP contact whitelist bypass triggers emergency override', () async {
      final repo = EmergencyCallsRepository();
      await repo.initialize();
      final engine = RuleEngineService();
      await engine.initialize();
      await engine.clearEmergencyOverride();

      // Add VIP contact
      await repo.addVipContact(
        const VipContact(
          id: 'vip_mom',
          name: 'Mother',
          phoneNumber: '+91 98765-11111',
          relationshipTag: 'Mom',
          avatarColor: Color(0xFFE11D48),
          isEnabled: true,
        ),
      );

      expect(repo.isVip('+91 98765 11111'), isTrue);
      expect(repo.isVip('9876511111'), isTrue);
      expect(repo.isVip('9999999999'), isFalse);

      // Process incoming call from VIP
      final result = await repo.processIncomingCall('9876511111');
      expect(result, equals('VIP_BYPASS'));
      expect(engine.emergencyOverride, isNotNull);
      expect(engine.currentEffectiveMode, equals(SilenceMode.normal));
    });

    test('Repeat call detection triggers only after required call threshold within interval', () async {
      final repo = EmergencyCallsRepository();
      await repo.initialize();
      final engine = RuleEngineService();
      await engine.initialize();
      await engine.clearEmergencyOverride();

      repo.setRepeatCallsEnabled(true);
      repo.setRepeatCallIntervalMinutes(5);
      repo.setRequiredCallCount(2);

      const unknownNumber = '9123456789';

      // Call 1 -> Should not trigger override yet
      final firstCall = await repo.processIncomingCall(unknownNumber);
      expect(firstCall, equals('IGNORED'));
      expect(engine.emergencyOverride, isNull);

      // Call 2 within window -> Should trigger emergency override!
      final secondCall = await repo.processIncomingCall(unknownNumber);
      expect(secondCall, equals('REPEAT_CALLER_OVERRIDE'));
      expect(engine.emergencyOverride, isNotNull);
      expect(engine.currentEffectiveMode, equals(SilenceMode.normal));
    });

    test('Disabled repeat call detection ignores repeated calls from unknown numbers', () async {
      final repo = EmergencyCallsRepository();
      await repo.initialize();
      final engine = RuleEngineService();
      await engine.initialize();
      await engine.clearEmergencyOverride();

      repo.setRepeatCallsEnabled(false);

      const unknownNumber = '9888888888';
      await repo.processIncomingCall(unknownNumber);
      final second = await repo.processIncomingCall(unknownNumber);

      expect(second, equals('IGNORED'));
      expect(engine.emergencyOverride, isNull);
    });

    test('VipContact JSON roundtrip serialization works', () {
      const vip = VipContact(
        id: 'vip_doc',
        name: 'Dr. Smith',
        phoneNumber: '+1-800-555-0199',
        relationshipTag: 'Doctor',
        avatarColor: Color(0xFF0284C7),
        isEnabled: true,
      );

      final json = vip.toJson();
      final restored = VipContact.fromJson(json);

      expect(restored.id, equals(vip.id));
      expect(restored.name, equals(vip.name));
      expect(restored.phoneNumber, equals(vip.phoneNumber));
      expect(restored.relationshipTag, equals(vip.relationshipTag));
      expect(restored.isEnabled, isTrue);
    });

    test('Call history logs incoming calls and detects important repeat callers', () async {
      final repo = EmergencyCallsRepository();
      await repo.initialize();
      await repo.clearCallHistory();

      const testPhone = '9876500000';
      expect(repo.isImportantCaller(testPhone), isFalse);

      // Process two calls
      await repo.processIncomingCall(testPhone, callerName: 'Important Client');
      await repo.processIncomingCall(testPhone, callerName: 'Important Client');

      expect(repo.callHistory.isNotEmpty, isTrue);
      expect(repo.callHistory.any((c) => c.phoneNumber == testPhone), isTrue);
      expect(repo.isImportantCaller(testPhone), isTrue);
    });

    test('Missed calls during active silent mode are added to missedSilentAlerts', () async {
      final repo = EmergencyCallsRepository();
      await repo.initialize();
      await repo.clearMissedSilentAlerts();
      final engine = RuleEngineService();
      await engine.initialize();
      await engine.setManualOverride(SilenceMode.silent);

      repo.setRepeatCallsEnabled(false);
      repo.setMissedCallAlertsEnabled(true);

      const caller = '5550199999';
      await repo.processIncomingCall(caller, isAnswered: false);

      expect(repo.missedSilentAlerts.any((a) => a.phoneNumber == caller), isTrue);
      await engine.clearManualOverride();
    });

    test('Flip to Silence settings and rule engine integration work correctly', () async {
      final repo = EmergencyCallsRepository();
      await repo.initialize();
      final engine = RuleEngineService();
      await engine.initialize();

      expect(repo.flipToSilenceEnabled, isTrue);
      await repo.setFlipSilenceMode(SilenceMode.silent);
      expect(repo.flipSilenceMode, equals(SilenceMode.silent));

      // Simulate phone placed face-down on table
      await engine.setFlipToSilence(true, mode: SilenceMode.silent);
      expect(engine.flipRule, isNotNull);
      expect(engine.currentEffectiveMode, equals(SilenceMode.silent));

      // Simulate phone picked up
      await engine.setFlipToSilence(false);
      expect(engine.flipRule, isNull);
    });

    test('MutedContact model serialization, deserialization, and initials', () {
      final contact = MutedContact(
        id: 'mute_123',
        name: 'Spam Telemarketer',
        phoneNumber: '+1 (555) 012-3456',
        isEnabled: true,
        addedAt: DateTime(2026, 11, 7, 10, 0),
      );

      expect(contact.initials, equals('ST'));
      final json = contact.toJson();
      final restored = MutedContact.fromJson(json);

      expect(restored.id, equals('mute_123'));
      expect(restored.name, equals('Spam Telemarketer'));
      expect(restored.phoneNumber, equals('+1 (555) 012-3456'));
      expect(restored.isEnabled, isTrue);
      expect(restored.addedAt, equals(contact.addedAt));
    });

    test('Muted Contacts management: add, toggle, delete, and settings', () async {
      final repo = EmergencyCallsRepository();
      await repo.initialize();

      expect(repo.mutedContactsEnabled, isTrue);
      expect(repo.muteMessagesFromMutedContacts, isTrue);

      await repo.setMutedContactsEnabled(false);
      expect(repo.mutedContactsEnabled, isFalse);

      await repo.setMuteMessagesFromMutedContacts(false);
      expect(repo.muteMessagesFromMutedContacts, isFalse);

      // Re-enable
      await repo.setMutedContactsEnabled(true);
      await repo.setMuteMessagesFromMutedContacts(true);

      // Add contact
      await repo.addMutedContact(
        name: 'Noisy Caller',
        phoneNumber: '+91 99999 88888',
      );
      expect(repo.mutedContacts.any((c) => c.name == 'Noisy Caller'), isTrue);
      final added = repo.mutedContacts.firstWhere((c) => c.name == 'Noisy Caller');

      // Matching check
      final match = repo.findMatchingMutedContact('9999988888');
      expect(match, isNotNull);
      expect(match!.name, equals('Noisy Caller'));

      // Toggle off individual contact
      await repo.toggleMutedContact(added.id, false);
      expect(repo.findMatchingMutedContact('9999988888'), isNull);

      // Toggle back on
      await repo.toggleMutedContact(added.id, true);
      expect(repo.findMatchingMutedContact('9999988888'), isNotNull);

      // Delete contact
      await repo.deleteMutedContact(added.id);
      expect(repo.findMatchingMutedContact('9999988888'), isNull);
      expect(repo.mutedContacts.any((c) => c.id == added.id), isFalse);
    });

    test('Incoming call from muted contact returns MUTED_CONTACT_SILENCED and prevents override', () async {
      final repo = EmergencyCallsRepository();
      await repo.initialize();
      final engine = RuleEngineService();
      await engine.initialize();
      await engine.clearEmergencyOverride();

      // Configure repeat calls enabled with threshold 2
      repo.setRepeatCallsEnabled(true);
      repo.setRequiredCallCount(2);

      // Add a muted contact
      await repo.addMutedContact(
        name: 'Annoying Stalker',
        phoneNumber: '9123400000',
      );

      // Process call from muted contact
      final res1 = await repo.processIncomingCall('9123400000');
      expect(res1, equals('MUTED_CONTACT_SILENCED'));
      expect(engine.emergencyOverride, isNull);

      // Second call within window must STILL be silenced and NOT trigger repeat override
      final res2 = await repo.processIncomingCall('9123400000');
      expect(res2, equals('MUTED_CONTACT_SILENCED'));
      expect(engine.emergencyOverride, isNull);
    });
  });
}
