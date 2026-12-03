import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:hive_flutter/hive_flutter.dart';

import 'package:transfarmation/core/utils/app_prefs.dart';
import 'package:transfarmation/features/onboarding/presentation/screens/onboarding_screen.dart';

/// The full app needs Firebase and a real database, so this exercises the
/// first thing a new user sees: onboarding, role choice and the hand-off to login.
void main() {
  late Directory dir;

  setUp(() {
    dir = Directory.systemTemp.createTempSync('hive_test');
    Hive.init(dir.path);
  });

  tearDown(() async {
    await Hive.close();
    dir.deleteSync(recursive: true);
  });

  Widget app() => MaterialApp.router(
    routerConfig: GoRouter(
      routes: [
        GoRoute(path: '/', builder: (_, _) => const OnboardingScreen()),
        GoRoute(path: '/login', builder: (_, _) => const Scaffold(body: Text('LOGIN PAGE'))),
      ],
    ),
  );

  testWidgets('the first screen explains the product, then the role is saved and login opens',
      (tester) async {
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();
    expect(find.text('Run your farm like a business'), findsOneWidget);
    for (final step in ['1. Record', '2. Plan', '3. Finance', '4. Sell']) {
      expect(find.text(step), findsOneWidget);
    }

    await tester.tap(find.text('Get started'));
    await tester.pumpAndSettle();
    expect(find.text('How will you use Transfarmation?'), findsOneWidget);

    await tester.ensureVisible(find.text('Lender'));
    await tester.tap(find.text('Lender'));
    await tester.pumpAndSettle();
    await tester.runAsync(() async {
      await tester.tap(find.text('Continue'));
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await tester.pumpAndSettle();

    expect(find.text('LOGIN PAGE'), findsOneWidget);
    final saved = await tester.runAsync(() async => (await AppPrefs.role, await AppPrefs.onboardingDone));
    expect(saved, ('Lender', true));
  });

  testWidgets('someone with an account goes straight to login', (tester) async {
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();
    await tester.runAsync(() async {
      await tester.tap(find.text('I already have an account'));
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await tester.pumpAndSettle();
    expect(find.text('LOGIN PAGE'), findsOneWidget);
    expect(await tester.runAsync(() => AppPrefs.onboardingDone), isTrue);
  });

  for (final size in const [Size(320, 568), Size(768, 1024), Size(1440, 900)]) {
    testWidgets('both steps fit a ${size.width.toInt()}x${size.height.toInt()} screen', (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(app());
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      await tester.tap(find.text('Get started'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      await tester.tap(find.text('Back'));
      await tester.pumpAndSettle();
      expect(find.text('Run your farm like a business'), findsOneWidget);
    });
  }
}
