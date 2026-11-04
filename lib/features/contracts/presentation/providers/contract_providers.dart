import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../domain/entities/farming_contract.dart';

import '../../../../core/providers/data_providers.dart';
import '../../../../core/providers/value_state.dart';

final contractsProvider = FutureProvider<List<FarmingContract>>((ref) async {
  // Reference data arrives from the cloud after the screen first opens; reload when it does.
  ref.watch(syncTickProvider);
  final repo = ref.watch(contractRepositoryImplProvider);
  return repo.getContracts();
});

// --- Filter ---
final contractFilterProvider = valueStateProvider<String>('all'); // all, open, applied, active

final filteredContractsProvider = FutureProvider<List<FarmingContract>>((ref) async {
  final all = await ref.watch(contractsProvider.future);
  final filter = ref.watch(contractFilterProvider);
  if (filter == 'all') return all;
  return all.where((c) => c.status == filter).toList();
});
