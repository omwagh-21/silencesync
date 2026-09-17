import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/material.dart';

import 'package:silencesync/app.dart';

void main() {
  testWidgets('shows the SilenceSync splash screen', (tester) async {
    await tester.pumpWidget(const SilenceSyncApp());
    expect(find.byType(Image), findsOneWidget);
  });

  testWidgets('opens the home page after splash', (tester) async {
    await tester.pumpWidget(const SilenceSyncApp());
    await tester.pump(const Duration(seconds: 2));
    expect(find.text('Stay in control of your sound'), findsOneWidget);
    expect(find.text('Sound profile'), findsOneWidget);
    expect(find.text('Schedules'), findsOneWidget);
  });
}
