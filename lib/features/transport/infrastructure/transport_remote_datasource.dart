import 'package:cloud_firestore/cloud_firestore.dart';

import '../domain/transport_job.dart';

/// The load board works online, so it reads Firestore directly. Sorting is
/// done here so no composite indexes are needed.
class TransportRemoteDataSource {
  final FirebaseFirestore firestore;
  TransportRemoteDataSource(this.firestore);

  CollectionReference<Map<String, dynamic>> get _col =>
      firestore.collection('transport_jobs');

  Stream<List<TransportJob>> _watch(Query<Map<String, dynamic>> q,
      {bool oldestFirst = false}) {
    return q.snapshots().map((s) {
      final list = [for (final d in s.docs) TransportJob.fromMap(d.id, d.data())];
      list.sort((a, b) => oldestFirst
          ? a.pickupDate.compareTo(b.pickupDate)
          : b.createdAt.compareTo(a.createdAt));
      return list;
    });
  }

  /// Loads nobody has taken yet, soonest pickup first.
  Stream<List<TransportJob>> watchOpen() =>
      _watch(_col.where('status', isEqualTo: 'open'), oldestFirst: true);

  Stream<List<TransportJob>> watchRequestedBy(String uid) =>
      _watch(_col.where('requesterId', isEqualTo: uid));

  Stream<List<TransportJob>> watchHauledBy(String uid) =>
      _watch(_col.where('transporterId', isEqualTo: uid));

  Future<void> post({
    required String requesterId,
    required String requesterName,
    required String cargo,
    required String quantity,
    required String origin,
    required String destination,
    required DateTime pickupDate,
  }) {
    final now = DateTime.now().toIso8601String();
    return _col.add({
      'requesterId': requesterId,
      'requesterName': requesterName,
      'cargo': cargo,
      'quantity': quantity,
      'origin': origin,
      'destination': destination,
      'pickupDate': pickupDate.toIso8601String(),
      'status': 'open',
      'createdAt': now,
    });
  }

  Future<void> accept(String id, String uid, String name) {
    return _col.doc(id).update({
      'status': 'accepted',
      'transporterId': uid,
      'transporterName': name,
      'acceptedAt': DateTime.now().toIso8601String(),
    });
  }

  /// The requester cancels or marks the job completed.
  Future<void> setStatus(String id, String status) {
    return _col.doc(id).update({
      'status': status,
      'updatedAt': DateTime.now().toIso8601String(),
    });
  }
}
