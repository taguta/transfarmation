import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/providers/data_providers.dart';
import '../../../auth/presentation/providers/auth_providers.dart';
import '../../../financing/presentation/providers/loan_providers.dart';
import '../../../ledger/domain/entities/ledger_entry.dart';
import '../../../ledger/presentation/providers/ledger_providers.dart';
import '../../../../core/alerts/proactive_alerts.dart';
import '../../../labor_management/presentation/providers/labor_providers.dart';
import '../../../weather/presentation/providers/weather_providers.dart';
import '../../domain/home_model.dart';
import '../../domain/today_items.dart';
import '../../infrastructure/home_model_store.dart';

final homeModelStoreProvider = Provider<HomeModelStore>((ref) {
  return HomeModelStore(ref.watch(databaseProvider));
});

/// The money figures on the home screen: the server's confirmed summary when
/// nothing is waiting, otherwise what this phone has recorded.
final homeFiguresProvider = FutureProvider<HomeFigures>((ref) async {
  ref.watch(syncTickProvider);
  final uid = ref.watch(activeFarmerIdProvider);
  final store = ref.watch(homeModelStoreProvider);

  // Watching these re-runs this when a line or payment is added or removed.
  final ledger = await ref.watch(ledgerEntriesProvider.future);
  final localOwed = ref.watch(outstandingBalanceProvider);

  return resolveHomeFigures(
    model: await store.load(uid),
    waitingChanges: await store.waitingMoneyChanges(uid),
    localBalance: ledger.isEmpty ? null : LedgerSummary.of(ledger).balance,
    localOwed: localOwed,
  );
});

/// What needs attention today, built on the phone from weather, farm tasks and
/// the crop calendar.
final todayItemsProvider = FutureProvider<List<TodayItem>>((ref) async {
  ref.watch(syncTickProvider);
  final db = ref.watch(databaseProvider);
  final uid = ref.watch(activeFarmerIdProvider);
  final weather = await ref.watch(weatherAlertsProvider.future);
  final tasks = await ref.watch(tasksProvider.future);
  final grows = await loadGrows(db, uid);
  return TodayItems.build(
    now: DateTime.now(),
    weather: weather,
    tasks: tasks,
    calendar: ref.watch(seasonalCalendarProvider),
    grows: grows,
  );
});
