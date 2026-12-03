import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/providers/data_providers.dart';
import '../../../../core/utils/app_prefs.dart';
import '../../../auth/presentation/providers/auth_providers.dart';
import '../../../farm_records/domain/entities/farm.dart';
import '../../../farm_records/presentation/providers/farm_record_providers.dart';
import '../../../feasibility/presentation/providers/feasibility_providers.dart';
import '../../../ledger/presentation/providers/ledger_providers.dart';
import '../../domain/farmer_readiness.dart';

/// Whether this account agreed to how its information is used. Remembered on
/// the phone; otherwise read once from the account record.
final consentRecordedProvider = FutureProvider.autoDispose<bool>((ref) async {
  final uid = ref.watch(activeFarmerIdProvider);
  if (await AppPrefs.consentSeen(uid)) return true;
  try {
    final doc = await ref.read(firestoreProvider).collection('users').doc(uid).get();
    if (doc.data()?['consentAt'] == null) return false;
    await AppPrefs.setConsentSeen(uid);
    return true;
  } catch (_) {
    // Offline and never seen on this phone: do not claim it.
    return false;
  }
});

final statementOpensProvider = FutureProvider.autoDispose<List<DateTime>>(
  (ref) => AppPrefs.statementOpens(ref.watch(activeFarmerIdProvider)),
);

/// Builds the checklist from what is on the phone.
ReadinessResult buildReadiness({
  required List<Farm> farms,
  required Iterable<DateTime> ledgerDates,
  required Iterable<DateTime> statementOpens,
  required bool hasPlan,
  required bool consentRecorded,
  required DateTime now,
}) {
  final tenure = farms
      .map((f) => f.landTenure)
      .firstWhere((t) => t != LandTenure.unknown, orElse: () => LandTenure.unknown);
  final since = now.subtract(const Duration(days: 30));
  final result = FarmerReadiness.evaluate(
    hasFarmProfile: farms.any((f) => f.fields.isNotEmpty),
    tenure: tenure,
    hasTenureEvidence: false,
    ledgerWeeksActive: FarmerReadiness.activeWeeks(ledgerDates),
    statementOpensLast30Days: statementOpens.where((d) => d.isAfter(since)).length,
    hasFeasibilityPlan: hasPlan,
    consentRecorded: consentRecorded,
  );
  // Documents cannot be attached yet, so do not ask for one.
  return ReadinessResult(result.checks.where((c) => c.id != 'tenure_evidence').toList());
}

final readinessProvider = FutureProvider.autoDispose<ReadinessResult>((ref) async {
  final farms = ref.watch(farmListProvider.future);
  final ledger = ref.watch(ledgerEntriesProvider.future);
  final plans = ref.watch(feasibilityPlansProvider.future);
  final opens = ref.watch(statementOpensProvider.future);
  final consent = ref.watch(consentRecordedProvider.future);
  final farmerId = ref.watch(activeFarmerIdProvider);

  return buildReadiness(
    farms: await farms,
    ledgerDates: (await ledger).map((e) => e.date),
    statementOpens: await opens,
    hasPlan: (await plans).any((p) => p.farmerId == farmerId),
    consentRecorded: await consent,
    now: DateTime.now(),
  );
});
