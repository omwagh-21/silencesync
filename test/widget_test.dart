import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:silencesync/app/app.dart';

void main() {
  testWidgets('shows the SilenceSync splash screen', (tester) async {
    await tester.pumpWidget(const SilenceSyncApp());
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(Image), findsOneWidget);
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
  });

  testWidgets('opens the home page after splash', (tester) async {
    await tester.pumpWidget(const SilenceSyncApp());
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
    expect(find.text('Stay in control of your sound'), findsOneWidget);
    expect(find.text('Sound profile'), findsOneWidget);
    expect(find.text('Schedules'), findsOneWidget);
  });
}
