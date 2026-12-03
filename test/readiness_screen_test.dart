import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:transfarmation/features/farm/domain/farmer_readiness.dart';
import 'package:transfarmation/features/farm/presentation/providers/readiness_providers.dart';
import 'package:transfarmation/features/farm/presentation/screens/readiness_screen.dart';
import 'package:transfarmation/features/farm_records/domain/entities/farm.dart';
import 'package:transfarmation/features/farm_records/presentation/providers/farm_record_providers.dart';
import 'package:transfarmation/features/feasibility/presentation/providers/feasibility_providers.dart';

void main() {
  const farm = Farm(
    id: 'f1', name: 'Home farm', farmerId: 'u1', totalHectares: 2, region: 'II', soilType: '',
    waterSource: 'rainfed', address: '', landTenure: LandTenure.resettlementPermit,
  );

  testWidgets('shows progress, the next step, tenure and that it is not a score, on a small phone',
      (tester) async {
    tester.view.physicalSize = const Size(320, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final result = buildReadiness(
      farms: const [farm],
      ledgerDates: const [],
      statementOpens: const [],
      hasPlan: false,
      consentRecorded: true,
      now: DateTime(2026, 12, 3),
    );

    await tester.pumpWidget(ProviderScope(
      overrides: [
        readinessProvider.overrideWith((ref) async => result),
        farmListProvider.overrideWith((ref) async => const [farm]),
        feasibilityPlansProvider.overrideWith((ref) async => const []),
      ],
      child: const MaterialApp(home: ReadinessScreen()),
    ));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('2 of 6 done'), findsOneWidget);
    expect(find.textContaining('Next: Add your farm'), findsOneWidget);
    expect(find.text('Home farm'), findsOneWidget);
    expect(find.text('Resettlement offer letter or permit'), findsOneWidget);
    expect(find.textContaining('not a credit score'), findsOneWidget);
    expect(find.textContaining('Land document'), findsNothing);
  });
}
