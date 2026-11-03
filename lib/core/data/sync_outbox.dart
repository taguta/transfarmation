import 'dart:convert';

import 'package:sqflite/sqflite.dart';

/// The one place that writes to the `sync_queue` table.
///
/// Repositories call [add] (inside their own transaction when they have one,
/// so the local row and its queued upload are saved together). The
/// `SyncService` reads the queue and sends each item to Firestore.
///
/// When the app moves to command documents (see the architecture doc), this
/// is the seam that changes: queued items become commands processed by
/// Cloud Functions, and callers stay the same.
class SyncOutbox {
  SyncOutbox._();

  static const table = 'sync_queue';

  /// Queues [payload] for upload as [type]. A newer change with the same [id]
  /// replaces an older one still waiting, so only the latest state is sent.
  static Future<void> add(
    DatabaseExecutor db, {
    required String id,
    required String type,
    required Map<String, Object?> payload,
  }) {
    return db.insert(
      table,
      {
        'id': id,
        'type': type,
        'payload': jsonEncode(payload),
        'retryCount': 0,
        'lastAttemptedAt': null,
        'lastError': null,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  /// Drops queued items that have not been sent yet.
  static Future<void> remove(DatabaseExecutor db, List<String> ids) async {
    if (ids.isEmpty) return;
    await db.delete(
      table,
      where: 'id IN (${List.filled(ids.length, '?').join(', ')})',
      whereArgs: ids,
    );
  }

  /// Whether an item with [id] is still waiting to be sent.
  static Future<bool> isQueued(DatabaseExecutor db, String id) async {
    final rows = await db.query(table, columns: ['id'], where: 'id = ?', whereArgs: [id], limit: 1);
    return rows.isNotEmpty;
  }

  /// Everything still waiting, fewest retries first.
  static Future<List<Map<String, Object?>>> pending(DatabaseExecutor db) =>
      db.query(table, orderBy: 'retryCount ASC, rowid ASC');
}
