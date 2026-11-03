import 'package:cloud_firestore/cloud_firestore.dart';
import '../../../domain/entities/savings_group.dart';

class SavingsRemoteDataSource {
  final FirebaseFirestore firestore;
  SavingsRemoteDataSource(this.firestore);

  // Contributions are not written from here: the phone sends a command and
  // the processCommand Cloud Function records it (see core/sync/command_types.dart).

  Future<List<SavingsGroup>> fetchGroups() async {
    final snap = await firestore.collection('savings_groups').get();
    return snap.docs.map((doc) {
      final d = doc.data();
      return SavingsGroup(
        id: doc.id,
        name: d['name'] as String? ?? '',
        description: d['description'] as String? ?? '',
        contributionAmount: (d['contributionAmount'] as num?)?.toDouble() ?? 0,
        frequency: d['frequency'] as String? ?? 'monthly',
        memberCount: d['memberCount'] as int? ?? 0,
        maxMembers: d['maxMembers'] as int? ?? 10,
        status: d['status'] as String? ?? 'active',
        nextPayoutDate: d['nextPayoutDate'] != null
            ? (d['nextPayoutDate'] as Timestamp).toDate()
            : DateTime.now(),
        nextRecipient: d['nextRecipient'] as String? ?? '',
        totalPool: (d['totalPool'] as num?)?.toDouble() ?? 0,
      );
    }).toList();
  }
}
