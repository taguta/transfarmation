import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/providers/data_providers.dart';
import '../../infrastructure/datasource/local/services_sqlite.dart';
import '../../infrastructure/repositories/services_repository_impl.dart';
import '../../domain/repositories/services_repository.dart';
import '../../domain/entities/service_partner.dart';

final servicesLocalDataSourceProvider = Provider<ServicesLocalDataSource>((ref) {
  return ServicesLocalDataSource(ref.watch(databaseProvider));
});

final servicesRepositoryProvider = Provider<ServicesRepository>((ref) {
  return ServicesRepositoryImpl(ref.watch(servicesLocalDataSourceProvider));
});

final dynamicServicesProvider = FutureProvider<List<ServicePartner>>((ref) {
  // Reference data arrives from the cloud after the screen first opens; reload when it does.
  ref.watch(syncTickProvider);
  return ref.watch(servicesRepositoryProvider).getServices();
});
