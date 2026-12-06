import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:focuslock/app/app.dart';
import 'package:focuslock/shared/providers/app_controller.dart';

void main() {
  testWidgets('first launch shows onboarding', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final c = AppController();
    await c.init();
    await tester.pumpWidget(ProviderScope(
      overrides: [appControllerProvider.overrideWith((ref) => c)],
      child: const FocusLockApp(),
    ));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.text('FocusLock'), findsWidgets);
    expect(find.text('Get started'), findsOneWidget);
    await tester.tap(find.text('Get started'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.text('Who is using FocusLock?'), findsOneWidget);
    expect(find.byType(Card), findsWidgets);
  });
}
