import 'package:sqflite/sqflite.dart';
import 'package:uuid/uuid.dart';

import 'sync_outbox.dart';

/// A change made on this device that has not reached the cloud yet.
class PendingChange {
  final String id;
  final String type;
  final int retryCount;
  final DateTime? lastAttemptedAt;
  final String? lastError;

  const PendingChange({
    required this.id,
    required this.type,
    required this.retryCount,
    this.lastAttemptedAt,
    this.lastError,
  });

  factory PendingChange.fromMap(Map<String, Object?> map) => PendingChange(
    id: map['id'] as String,
    type: map['type'] as String,
    retryCount: map['retryCount'] as int? ?? 0,
    lastAttemptedAt: map['lastAttemptedAt'] == null
        ? null
        : DateTime.tryParse(map['lastAttemptedAt'] as String),
    lastError: map['lastError'] as String?,
  );
}

/// What screens and providers use to send changes and see what is pending.
/// Screens never touch SQLite or Firestore directly.
///
/// [LocalDataStore] is today's implementation: it queues the change in the
/// local outbox, and `SyncService` uploads it. A `FirestoreDataStore` that
/// writes command documents (see the architecture doc) can replace it without
/// changing any screen.
abstract class DataStore {
  /// Records a change of [type] and queues it for the cloud. Completes as
  /// soon as it is saved on the device, online or offline, and returns its
  /// id. With [id], a newer change with the same id replaces an older one
  /// that is still waiting.
  Future<String> sendCommand(String type, Map<String, Object?> payload, {String? id});

  /// Changes saved on this device that the cloud has not accepted yet.
  Future<List<PendingChange>> pendingChanges();
}

class LocalDataStore implements DataStore {
  LocalDataStore(this._db);

  final Database _db;

  @override
  Future<String> sendCommand(String type, Map<String, Object?> payload, {String? id}) async {
    final key = id ?? const Uuid().v4();
    await SyncOutbox.add(_db, id: key, type: type, payload: payload);
    return key;
  }

  @override
  Future<List<PendingChange>> pendingChanges() async =>
      (await SyncOutbox.pending(_db)).map(PendingChange.fromMap).toList();
}
