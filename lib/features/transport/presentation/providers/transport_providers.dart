import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/providers/data_providers.dart';
import '../../../auth/presentation/providers/auth_providers.dart';
import '../../domain/transport_job.dart';
import '../../infrastructure/transport_remote_datasource.dart';

final transportRemoteProvider = Provider<TransportRemoteDataSource>(
  (ref) => TransportRemoteDataSource(ref.watch(firestoreProvider)),
);

final openJobsProvider = StreamProvider<List<TransportJob>>(
  (ref) => ref.watch(transportRemoteProvider).watchOpen(),
);

final myRequestsProvider = StreamProvider<List<TransportJob>>((ref) {
  final uid = ref.watch(currentFarmerIdProvider);
  if (uid == null) return const Stream.empty();
  return ref.watch(transportRemoteProvider).watchRequestedBy(uid);
});

final myHaulsProvider = StreamProvider<List<TransportJob>>((ref) {
  final uid = ref.watch(currentFarmerIdProvider);
  if (uid == null) return const Stream.empty();
  return ref.watch(transportRemoteProvider).watchHauledBy(uid);
});
