import '../../features/farm_records/domain/field_boundary.dart';
import 'dart:convert';
import 'dart:math';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart' show debugPrint;
import 'package:sqflite/sqflite.dart';
import '../../features/financing/infrastructure/datasource/remote/loan_firestore.dart';
import 'command_outcomes.dart';
import 'command_types.dart';

/// Thrown while preparing an item whose cloud copy is newer than the change
/// queued on this device. The item is parked for the farmer to decide.
class SyncConflict implements Exception {
  final String message;
  SyncConflict(this.message);
  @override
  String toString() => message;
}

/// Processes the sync_queue table, retrying failed remote writes.
///
/// Rules this class keeps:
/// * A queued item is removed, and its local row marked synced, only after the
///   cloud has accepted the write.
/// * One rejected write never blocks the others: if a batch fails, each item is
///   retried on its own so the good ones still go through.
/// * A change that would overwrite a newer cloud copy is parked, not dropped.
/// * Items that keep failing stop retrying after [maxRetries] and are shown on
///   the sync screen with the last error, where the farmer can retry or discard.
class SyncService {
  final Database db;
  final LoanRemoteDataSource loanRemote;
  final FirebaseFirestore firestore;

  SyncService(this.db, this.loanRemote, this.firestore);

  static const maxRetries = 10;

  bool _running = false;

  /// Pushes queued changes to the cloud. Safe to call often: a call made while
  /// a run is in progress is skipped, because that run will pick the items up
  /// on the next tick.
  Future<void> processQueue() async {
    if (_running) return;
    _running = true;
    try {
      await _processQueueOnce();
    } catch (e) {
      debugPrint('SyncService: run failed: $e');
    } finally {
      _running = false;
    }
  }

  /// Puts a parked or failed item back in the queue. With [force], the
  /// conflict check passes, so the device's version overwrites the cloud copy.
  Future<void> retry(String id, {bool force = false}) async {
    final rows = await db.query('sync_queue', where: 'id = ?', whereArgs: [id], limit: 1);
    if (rows.isEmpty) return;
    var payload = rows.first['payload'] as String;
    if (force) {
      final map = jsonDecode(payload) as Map<String, dynamic>;
      if (map.containsKey('updatedAt')) map['updatedAt'] = _nowUtc();
      payload = jsonEncode(map);
    }
    await db.update(
      'sync_queue',
      {'retryCount': 0, 'lastAttemptedAt': null, 'lastError': null, 'payload': payload},
      where: 'id = ?',
      whereArgs: [id],
    );
    await processQueue();
  }

  /// Drops a queued change. The local row is marked synced so the next cloud
  /// pull replaces it with the cloud copy.
  Future<void> discard(String id) async {
    final rows = await db.query('sync_queue', where: 'id = ?', whereArgs: [id], limit: 1);
    if (rows.isEmpty) return;
    final type = rows.first['type'] as String;
    final payload = jsonDecode(rows.first['payload'] as String) as Map<String, dynamic>;
    await db.delete('sync_queue', where: 'id = ?', whereArgs: [id]);
    if (isCommandType(type)) {
      // A money record the server never accepted: undo it on this phone.
      await CommandOutcomes(db).apply('discard_$id', {
        'type': commandTypeFor[type],
        'status': 'rejected',
        'payload': payload,
        'message': 'You discarded this change before it was sent.',
      });
      return;
    }
    await _markSynced(type, payload);
  }

  Future<void> _processQueueOnce() async {
    final now = DateTime.now();
    final items = await db.query(
      'sync_queue',
      where: 'retryCount < ?',
      whereArgs: [maxRetries],
      // Oldest first, so a create is sent before a later change to it.
      orderBy: 'rowid ASC',
      // A Firestore batch holds at most 500 writes; leave headroom and let the
      // next run pick up the rest.
      limit: 400,
    );

    if (items.isEmpty) return;

    final ready = <Map<String, Object?>>[];

    for (final item in items) {
      final retryCount = item['retryCount'] as int? ?? 0;
      final lastAttemptedAt = item['lastAttemptedAt'] as String?;

      if (lastAttemptedAt != null) {
        final lastAttempt = DateTime.tryParse(lastAttemptedAt);
        final backoffSeconds = pow(2, retryCount).toInt() * 60;
        if (lastAttempt != null && now.difference(lastAttempt).inSeconds < backoffSeconds) {
          continue;
        }
      }

      try {
        final type = item['type'] as String;
        final payload = _payloadOf(item);
        await _checkConflict(type, payload);
        // Dry run: build the write once so a malformed item fails here, alone.
        await _addToBatch(item['id'] as String, type, payload, firestore.batch());
        ready.add(item);
      } on StateError {
        // Signed out: keep the item queued without using up a retry.
        continue;
      } on SyncConflict catch (e) {
        await _park(item['id'] as String, e.toString());
      } catch (e) {
        await _fail(item, e);
      }
    }

    if (ready.isEmpty) return;

    // Fast path: everything in one atomic batch.
    var committed = false;
    try {
      final batch = firestore.batch();
      for (final item in ready) {
        await _addToBatch(item['id'] as String, item['type'] as String, _payloadOf(item), batch);
      }
      await batch.commit();
      committed = true;
    } catch (e) {
      debugPrint('SyncService: batch of ${ready.length} failed ($e); sending one by one');
    }
    if (committed) {
      // The cloud has everything: a local bookkeeping error must never cause
      // the batch to be sent again.
      for (final item in ready) {
        await _complete(item);
      }
      return;
    }

    // Slow path: one write per commit, so a rejected item cannot block the rest.
    for (final item in ready) {
      try {
        final batch = firestore.batch();
        await _addToBatch(item['id'] as String, item['type'] as String, _payloadOf(item), batch);
        await batch.commit();
        await _complete(item);
      } on StateError {
        continue;
      } catch (e) {
        // A command is created once and never edited, so sending it a second
        // time (after an acknowledgement was lost) is refused. If it is
        // already there, the server has it.
        if (isCommandType(item['type'] as String) && await _commandExists(item['id'] as String)) {
          await _complete(item);
        } else {
          await _fail(item, e);
        }
      }
    }
  }

  Future<bool> _commandExists(String cmdId) async {
    try {
      final snap = await firestore
          .collection('users')
          .doc(_uid())
          .collection('commands')
          .doc(cmdId)
          .get();
      return snap.exists;
    } catch (_) {
      return false;
    }
  }

  Map<String, dynamic> _payloadOf(Map<String, Object?> item) =>
      jsonDecode(item['payload'] as String) as Map<String, dynamic>;

  /// Called only after the cloud accepted the write.
  Future<void> _complete(Map<String, Object?> item) async {
    await db.delete('sync_queue', where: 'id = ?', whereArgs: [item['id']]);
    // A command is only a request. Its local row is marked synced when the
    // server reports it applied (see CommandOutcomes), not when it is sent.
    if (isCommandType(item['type'] as String)) return;
    try {
      await _markSynced(item['type'] as String, _payloadOf(item));
    } catch (e) {
      debugPrint('SyncService: sent ${item['id']} but could not mark it synced: $e');
    }
  }

  Future<void> _fail(Map<String, Object?> item, Object error) async {
    final retryCount = (item['retryCount'] as int? ?? 0) + 1;
    debugPrint('SyncService: ${item['type']} ${item['id']} failed (try $retryCount): $error');
    await db.update(
      'sync_queue',
      {
        'retryCount': retryCount,
        'lastAttemptedAt': DateTime.now().toIso8601String(),
        'lastError': _short(error),
      },
      where: 'id = ?',
      whereArgs: [item['id']],
    );
  }

  /// Stops retrying an item and records why, so the sync screen can show it.
  Future<void> _park(String id, String reason) async {
    await db.update(
      'sync_queue',
      {
        'retryCount': maxRetries,
        'lastAttemptedAt': DateTime.now().toIso8601String(),
        'lastError': reason,
      },
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  static String _short(Object error) {
    final s = error.toString();
    return s.length > 300 ? '${s.substring(0, 300)}...' : s;
  }

  static String _nowUtc() => DateTime.now().toUtc().toIso8601String();

  static DateTime? _parseTime(Object? v) {
    if (v is Timestamp) return v.toDate();
    if (v is String) return DateTime.tryParse(v);
    return null;
  }

  /// Refuses to overwrite a cloud copy that changed after this device's edit.
  Future<void> _checkConflict(String type, Map<String, dynamic> payload) async {
    if (!payload.containsKey('id') || !payload.containsKey('updatedAt')) return;
    final collection = _getCollectionForType(type);
    if (collection == null) return;
    final localUpdatedAt = _parseTime(payload['updatedAt']);
    if (localUpdatedAt == null) return;
    final DocumentSnapshot<Map<String, dynamic>> remoteDoc;
    try {
      remoteDoc = await firestore.collection(collection).doc(payload['id'] as String).get();
    } catch (_) {
      // Unreadable (offline, or not created yet): let the write decide.
      return;
    }
    if (!remoteDoc.exists) return;
    final remoteUpdatedAt = _parseTime(remoteDoc.data()?['updatedAt']);
    if (remoteUpdatedAt != null && remoteUpdatedAt.isAfter(localUpdatedAt)) {
      throw SyncConflict(
        'The cloud copy was changed on ${remoteUpdatedAt.toLocal()}, after this '
        'change was made on this phone.',
      );
    }
  }

  Future<void> _markSynced(String type, Map<String, dynamic> payload) async {
    final id = payload['id'] as String?;
    if (id == null) return;

    final table = switch (type) {
      'loan' => 'loans',
      'ledger_entry' || 'ledger_void' || 'ledger_delete' => 'ledger_entries',
      'loan_payment' => 'loan_payments',
      'savings_transaction' => 'savings_transactions',
      'farm' => 'farms',
      'farm_field' => 'farm_fields',
      'livestock' => 'livestock_records',
      'diagnosis' => 'diagnosis_results',
      'subsidy_application' => 'subsidy_applications',
      'marketplace_listing' => 'marketplace_listings',
      'marketplace_product' => 'marketplace_products',
      'marketplace_offer' || 'marketplace_offer_response' => 'marketplace_offers',
      // farm_profile has no isSynced column; profiles are not mirrored back.
      'forum_post' => 'forum_posts',
      'iot_sensor' => 'iot_sensors',
      'worker' => 'farm_workers',
      'farm_task' => 'farm_tasks',
      'feasibility_plan' => 'feasibility_plans',
      'data_share' => 'data_shares',
      _ => null,
    };

    if (table != null) {
      await db.update(table, {'isSynced': 1}, where: 'id = ?', whereArgs: [id]);
    }
  }

  String _uid() {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) throw StateError('Sign in to sync this item');
    return uid;
  }

  /// Stamps the signed-in user as owner (in [ownerField]) and the time, so
  /// per-user rules and queries work. Throws when signed out, which leaves the
  /// item in the queue for a retry.
  Map<String, dynamic> _owned(Map<String, dynamic> payload, [String ownerField = 'farmerId']) {
    final uid = _uid();
    return {
      ...payload,
      ownerField: uid,
      'updatedAt': _nowUtc(),
    };
  }

  /// [_owned] without the phone-only `isSynced` flag, for a document that is
  /// written as it is.
  Map<String, dynamic> _ownedDoc(Map<String, dynamic> payload, [String ownerField = 'farmerId']) =>
      _owned(payload, ownerField)..remove('isSynced');

  Future<void> _addToBatch(
    String queueId,
    String type,
    Map<String, dynamic> payload,
    WriteBatch batch,
  ) async {
    if (isCommandType(type)) {
      _addCommand(batch, queueId, type, payload);
      return;
    }
    switch (type) {
      case 'loan':
        final ref = firestore.collection('loans').doc(payload['id']);
        batch.set(ref, _owned(payload));

      case 'farm':
        final fullFarm = await _buildFarmDocument(payload['id'] as String, payload);
        final ref = firestore.collection('farms').doc(payload['id']);
        batch.set(ref, _owned(fullFarm));

      case 'farm_field':
      case 'livestock':
        // When a nested entity changes, push the whole parent farm to embed it.
        final farmId = payload['farmId'] as String;
        final parentFarmList = await db.query('farms', where: 'id = ?', whereArgs: [farmId], limit: 1);
        if (parentFarmList.isEmpty) {
          throw ArgumentError('Farm $farmId is not on this phone');
        }
        final fullFarm = await _buildFarmDocument(farmId, parentFarmList.first);
        final ref = firestore.collection('farms').doc(farmId);
        batch.set(ref, _owned(fullFarm));

      // Money records. With server commands on (kServerCommands) the phone
      // only asks and the Cloud Function writes; otherwise it writes the
      // documents itself and the security rules check them.
      case 'ledger_entry':
        final ref = firestore.collection('ledger_entries').doc(payload['id']);
        batch.set(ref, {
          ..._ownedDoc(payload),
          'voidedAt': null,
        });

      case 'ledger_void':
      case 'ledger_delete':
        final ref = firestore.collection('ledger_entries').doc(payload['id']);
        batch.update(ref, {
          'voidedAt': payload['voidedAt'] ?? _nowUtc(),
          'updatedAt': _nowUtc(),
        });

      case 'loan_payment':
        final ref = firestore.collection('loan_payments').doc(payload['id']);
        batch.set(ref, _ownedDoc(payload));

      case 'savings_transaction':
        final ref = firestore.collection('savings_transactions').doc(payload['id']);
        batch.set(ref, {
          ..._ownedDoc(payload, 'memberId'),
          'type': 'contribution',
          'isConfirmed': false,
        });

      case 'savings_group_join':
        final uid = _uid();
        final groupId = payload['groupId'] as String;
        batch.set(firestore.collection('savings_group_members').doc('${groupId}_$uid'), {
          'groupId': groupId,
          'farmerId': uid,
          'status': 'active',
          'joinedAt': _nowUtc(),
        });

      // The server-built home summary only exists with server commands on.
      case 'home_rebuild':
        break;

      case 'group_order_join':
        final uid = _uid();
        final ref = firestore.collection('group_orders').doc(payload['orderId'])
            .collection('participants').doc(uid);
        batch.set(ref, _owned(payload));

      case 'contract_application':
        final uid = _uid();
        final ref = firestore.collection('farming_contracts').doc(payload['contractId'])
            .collection('applications').doc(uid);
        batch.set(ref, _owned(payload));

      case 'diagnosis':
        final ref = firestore.collection('diagnosis_results').doc(payload['id']);
        batch.set(ref, _owned(payload));

      case 'diagnosis_escalation':
        final ref = firestore.collection('diagnosis_escalations').doc(payload['id']);
        batch.set(ref, _owned(payload));

      case 'subsidy_application':
        final ref = firestore.collection('subsidy_applications').doc(payload['id']);
        batch.set(ref, _owned(payload));

      case 'marketplace_listing':
        final ref = firestore.collection('marketplace_listings').doc(payload['id']);
        batch.set(ref, _owned(payload));

      case 'marketplace_product':
        final ref = firestore.collection('marketplace_products').doc(payload['id']);
        batch.set(ref, _owned(payload, 'sellerId'));

      case 'marketplace_offer':
        final ref = firestore.collection('marketplace_offers').doc(payload['id']);
        batch.set(ref, _owned(payload, 'buyerId'));

      case 'marketplace_offer_response':
        final ref = firestore.collection('marketplace_offers').doc(payload['id']);
        batch.update(ref, {
          'status': payload['status'],
          'respondedAt': payload['respondedAt'],
          'updatedAt': _nowUtc(),
        });

      case 'marketplace_delete':
        final ref = firestore.collection('marketplace_products').doc(payload['id']);
        batch.delete(ref);

      case 'user_profile':
        final uid = _uid();
        final ref = firestore.collection('users').doc(uid);
        batch.set(ref, {...payload, 'userId': uid}, SetOptions(merge: true));

      case 'forum_post':
        final ref = firestore.collection('forum_posts').doc(payload['id']);
        batch.set(ref, _owned(payload, 'authorId'));

      case 'iot_sensor':
        final ref = firestore.collection('iot_sensors').doc(payload['id']);
        batch.set(ref, _owned(payload));

      case 'worker':
        final ref = firestore.collection('farm_workers').doc(payload['id']);
        batch.set(ref, _owned(payload));

      case 'farm_task':
        final ref = firestore.collection('farm_tasks').doc(payload['id']);
        batch.set(ref, _owned(payload));

      case 'booking':
        final ref = firestore.collection('bookings').doc(payload['id']);
        batch.set(ref, _owned(payload));

      case 'feasibility_plan':
        final ref = firestore.collection('feasibility_plans').doc(payload['id']);
        batch.set(ref, _owned(payload));

      // Read state for notifications lives on the device only for now.
      case 'notification_read':
      case 'notification_mark_all_read':
        break;

      case 'data_share':
        final ref = firestore.collection('data_shares').doc(payload['id']);
        batch.set(ref, _owned(payload));

      case 'data_deletion_request':
        final ref = firestore.collection('deletion_requests').doc(payload['id']);
        batch.set(ref, _owned(payload));

      default:
        // Never drop an item we do not understand: fail it so it stays queued.
        throw ArgumentError('Unknown sync type: $type');
    }
  }

  void _addCommand(WriteBatch batch, String cmdId, String type, Map<String, dynamic> payload) {
    final ref = firestore.collection('users').doc(_uid()).collection('commands').doc(cmdId);
    batch.set(ref, {
      'type': commandTypeFor[type],
      'payload': commandPayload(payload),
      'schemaVersion': 1,
      'status': 'pending',
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  Future<Map<String, dynamic>> _buildFarmDocument(String farmId, Map<String, dynamic> baseData) async {
    final fields = await db.query('farm_fields', where: 'farmId = ?', whereArgs: [farmId]);
    final livestock = await db.query('livestock_records', where: 'farmId = ?', whereArgs: [farmId]);

    final base = Map<String, dynamic>.from(baseData)..remove('isSynced');
    return {
      ...base,
      'crops': fields.map((f) => {
        'id': f['id'],
        'name': f['name'],
        'cropName': f['currentCrop'] ?? 'Unknown',
        'areHectares': (f['hectares'] as num?)?.toDouble() ?? 0.0,
        'season': f['season'],
        'status': f['status'] ?? 'planted',
        'expectedYield': (f['yieldTonnes'] as num?)?.toDouble(),
        'plantedDate': f['plantedDate'],
        'boundary': FieldBoundary.fromJsonText(f['boundaryJson'] as String?).points.map((p) => p.toJson()).toList(),
      }).toList(),
      'livestock': [
        for (final l in livestock) Map<String, dynamic>.from(l)..remove('isSynced'),
      ],
    };
  }

  String? _getCollectionForType(String type) {
    return switch (type) {
      'marketplace_listing' => 'marketplace_listings',
      'marketplace_product' => 'marketplace_products',
      'forum_post' => 'forum_posts',
      'iot_sensor' => 'iot_sensors',
      'worker' => 'farm_workers',
      'farm_task' => 'farm_tasks',
      'feasibility_plan' => 'feasibility_plans',
      _ => null,
    };
  }
}
