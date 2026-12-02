import 'package:flutter_test/flutter_test.dart';
import 'package:transfarmation/features/farm/domain/farmer_readiness.dart';

ReadinessResult _eval({
  bool farm = true,
  LandTenure tenure = LandTenure.customary,
  bool evidence = false,
  int weeks = 4,
  int opens = 2,
  bool plan = true,
  bool consent = true,
}) =>
    FarmerReadiness.evaluate(
      hasFarmProfile: farm,
      tenure: tenure,
      hasTenureEvidence: evidence,
      ledgerWeeksActive: weeks,
      statementOpensLast30Days: opens,
      hasFeasibilityPlan: plan,
      consentRecorded: consent,
    );

void main() {
  test('ready when every required check is met; evidence is optional', () {
    final r = _eval();
    expect(r.isReady, isTrue);
    expect(r.nextStep, isNull);
    expect(r.checks.length, 7);
    expect(r.metCount, 6);
  });

  test('unknown tenure blocks readiness and is the next step', () {
    final r = _eval(tenure: LandTenure.unknown);
    expect(r.isReady, isFalse);
    expect(r.nextStep?.id, 'land_tenure');
  });

  test('next step follows checklist order', () {
    final r = _eval(consent: false, plan: false);
    expect(r.nextStep?.id, 'consent');
  });

  test('ledger and statement thresholds are inclusive', () {
    expect(_eval(weeks: 3).isReady, isFalse);
    expect(_eval(weeks: 4).isReady, isTrue);
    expect(_eval(opens: 1).isReady, isFalse);
    expect(_eval(opens: 2).isReady, isTrue);
  });

  test('tenure evidence never blocks', () {
    final r = _eval(evidence: false);
    final ev = r.checks.firstWhere((c) => c.id == 'tenure_evidence');
    expect(ev.met, isFalse);
    expect(ev.required, isFalse);
    expect(r.isReady, isTrue);
  });

  group('activeWeeks', () {
    test('empty gives zero', () {
      expect(FarmerReadiness.activeWeeks([]), 0);
    });

    test('same day twice counts once', () {
      final d = DateTime(2026, 3, 4, 8);
      expect(FarmerReadiness.activeWeeks([d, DateTime(2026, 3, 4, 20)]), 1);
    });

    test('dates a week or more apart land in different weeks', () {
      // 14 days apart can never share a 7-day block.
      expect(
        FarmerReadiness.activeWeeks([DateTime(2026, 3, 1), DateTime(2026, 3, 15)]),
        2,
      );
    });

    test('four entries spread over four weeks give four', () {
      final dates = [for (var i = 0; i < 4; i++) DateTime(2026, 3, 1 + i * 7)];
      expect(FarmerReadiness.activeWeeks(dates), 4);
    });
  });
}
