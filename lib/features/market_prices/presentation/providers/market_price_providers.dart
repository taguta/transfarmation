import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../domain/entities/commodity.dart';
import '../../../../core/providers/data_providers.dart';
import '../../../../core/providers/value_state.dart';

final commoditiesProvider = FutureProvider<List<Commodity>>((ref) {
  // Reference data arrives from the cloud after the screen first opens; reload when it does.
  ref.watch(syncTickProvider);
  final repo = ref.watch(marketPriceRepositoryImplProvider);
  return repo.getCommodities();
});

// --- Filtered by category ---
final selectedCategoryProvider = valueStateProvider<String?>(null);

final filteredCommoditiesProvider = FutureProvider<List<Commodity>>((ref) async {
  final all = await ref.watch(commoditiesProvider.future);
  final cat = ref.watch(selectedCategoryProvider);
  if (cat == null) return all;
  return all.where((c) => c.category == cat).toList();
});
