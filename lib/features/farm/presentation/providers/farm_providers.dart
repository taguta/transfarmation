import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../domain/entities/farm.dart';
import '../../infrastructure/datasource/farm_profile_store.dart';
import '../../../../core/providers/data_providers.dart';
import '../../../auth/presentation/providers/auth_providers.dart';

final farmProfileRepositoryProvider = Provider<FarmProfileStore>((ref) {
  return FarmProfileStore(ref.watch(databaseProvider));
});

class FarmNotifier extends AsyncNotifier<Farm> {
  @override
  Future<Farm> build() async {
    final store = ref.watch(farmProfileRepositoryProvider);
    final saved = await store.load();
    if (saved != null) return saved;

    // First use on this device: start with an empty profile.
    final initialFarm = Farm(
      id: 'farm-001',
      farmerId: ref.read(activeFarmerIdProvider),
      name: 'My Farm',
      province: 'Mashonaland East',
      sizeHectares: 0,
      farmingMethod: FarmingMethod.rainfed,
      crops: [],
      livestock: [],
    );
    await store.save(initialFarm);
    return initialFarm;
  }

  Future<void> addCrop(CropRecord crop) async {
    final currentFarm = state.value;
    if (currentFarm == null) return;
    await ref.read(farmProfileRepositoryProvider).save(Farm(
      id: currentFarm.id,
      farmerId: currentFarm.farmerId,
      name: currentFarm.name,
      province: currentFarm.province,
      sizeHectares: currentFarm.sizeHectares,
      farmingMethod: currentFarm.farmingMethod,
      crops: [...currentFarm.crops, crop],
      livestock: currentFarm.livestock,
    ));
    if (ref.mounted) ref.invalidateSelf();
  }

  Future<void> updateFarmProfile(double sizeHectares, String farmName) async {
    final currentFarm = state.value;
    if (currentFarm == null) return;
    await ref.read(farmProfileRepositoryProvider).save(Farm(
      id: currentFarm.id,
      farmerId: currentFarm.farmerId,
      name: farmName,
      province: currentFarm.province,
      sizeHectares: sizeHectares,
      farmingMethod: currentFarm.farmingMethod,
      crops: currentFarm.crops,
      livestock: currentFarm.livestock,
    ));
    if (ref.mounted) ref.invalidateSelf();
  }
}

final farmProvider = AsyncNotifierProvider<FarmNotifier, Farm>(FarmNotifier.new);
