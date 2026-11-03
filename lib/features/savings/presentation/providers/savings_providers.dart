import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../domain/entities/savings_group.dart';

import '../../../../core/providers/data_providers.dart';
import '../../../auth/presentation/providers/auth_providers.dart';

final savingsGroupsProvider = FutureProvider<List<SavingsGroup>>((ref) async {
  final repo = ref.watch(savingsRepositoryImplProvider);
  return repo.getGroups(ref.watch(activeFarmerIdProvider));
});

/// The signed-in member's own contributions and payouts, newest first.
final savingsTransactionsProvider = FutureProvider<List<SavingsTransaction>>((ref) async {
  ref.watch(syncTickProvider);
  final local = ref.watch(savingsLocalDataSourceProvider);
  return local.getMemberTransactions(ref.watch(activeFarmerIdProvider));
});

/// The ids of the savings groups the signed-in farmer belongs to. The server
/// records membership (see the `savings.join` command), so this reads it from
/// Firestore, which keeps its own offline copy.
final savingsMembershipProvider = StreamProvider<Set<String>>((ref) {
  final uid = ref.watch(activeFarmerIdProvider);
  if (uid.isEmpty) return Stream.value(<String>{});
  return FirebaseFirestore.instance
      .collection('savings_group_members')
      .where('farmerId', isEqualTo: uid)
      .snapshots()
      .map((s) => {for (final d in s.docs) d.data()['groupId'] as String});
});
