import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/providers/data_providers.dart';
import '../../../auth/presentation/providers/auth_providers.dart';
import '../../domain/entities/ledger_entry.dart';
import '../../infrastructure/repositories/ledger_repository.dart';

final ledgerRepositoryProvider = Provider<LedgerRepository>((ref) {
  return LedgerRepository(ref.watch(databaseProvider));
});

final ledgerEntriesProvider = FutureProvider<List<LedgerEntry>>((ref) {
  // Lines restored from the cloud on a new phone arrive through a sync pull.
  ref.watch(syncTickProvider);
  final farmerId = ref.watch(activeFarmerIdProvider);
  return ref.watch(ledgerRepositoryProvider).getEntries(farmerId: farmerId);
});
