import 'package:sqflite/sqflite.dart';
import '../../domain/entities/ledger_entry.dart';
import 'package:transfarmation/core/data/sync_outbox.dart';

/// Offline-first ledger: SQLite is the source of truth, writes are queued for sync.
///
/// Once a line has reached the cloud it is never deleted there. Removing it
/// marks it void (`voidedAt`), so the record a lender relies on keeps its
/// history. A line that never left the phone is simply deleted.
class LedgerRepository {
  final Database db;
  LedgerRepository(this.db);

  /// Live (not voided) entries for [farmerId]. Without an id every row is
  /// returned, so callers that show data to a person must always pass one.
  Future<List<LedgerEntry>> getEntries({String? farmerId}) async {
    final rows = await db.query(
      'ledger_entries',
      where: farmerId == null ? 'voidedAt IS NULL' : 'farmerId = ? AND voidedAt IS NULL',
      whereArgs: farmerId == null ? null : [farmerId],
      orderBy: 'date DESC',
    );
    return rows.map(LedgerEntry.fromMap).toList();
  }

  Future<void> addEntry(LedgerEntry e) => addEntries([e]);

  /// Saves several entries in one transaction (e.g. the lines of a sale).
  Future<void> addEntries(List<LedgerEntry> entries) async {
    final now = DateTime.now().toUtc().toIso8601String();
    await db.transaction((txn) async {
      for (final e in entries) {
        await txn.insert('ledger_entries', {...e.toMap(), 'isSynced': 0, 'voidedAt': null},
            conflictAlgorithm: ConflictAlgorithm.replace);
        await SyncOutbox.add(txn, id: 'ledger_${e.id}', type: 'ledger_entry', payload: {...e.toMap(), 'updatedAt': now});
        // A re-saved entry cancels any pending void for it.
        await txn.delete('sync_queue',
            where: 'id IN (?, ?)', whereArgs: ['ledger_void_${e.id}', 'ledger_del_${e.id}']);
      }
    });
  }

  /// Removes an entry, and the rest of its group (e.g. all lines of one sale).
  /// Lines already in the cloud are voided there on the next sync; lines that
  /// never left the phone are deleted.
  Future<void> deleteEntry(String id) async {
    final row = await db.query('ledger_entries', where: 'id = ?', whereArgs: [id], limit: 1);
    if (row.isEmpty) return;
    final groupId = row.first['groupId'] as String?;
    final victims = groupId == null
        ? row
        : await db.query('ledger_entries', where: 'groupId = ?', whereArgs: [groupId]);
    final voidedAt = DateTime.now().toUtc().toIso8601String();

    await db.transaction((txn) async {
      for (final v in victims) {
        final vid = v['id'] as String;
        final queued = await txn.query('sync_queue',
            where: 'id = ?', whereArgs: ['ledger_$vid'], limit: 1);
        final inCloud = (v['isSynced'] as int? ?? 0) == 1;

        if (!inCloud && queued.isNotEmpty) {
          // Never reached the cloud: drop the queued create and the row.
          await txn.delete('sync_queue', where: 'id = ?', whereArgs: ['ledger_$vid']);
          await txn.delete('ledger_entries', where: 'id = ?', whereArgs: [vid]);
          continue;
        }

        await txn.update('ledger_entries', {'voidedAt': voidedAt, 'isSynced': 0},
            where: 'id = ?', whereArgs: [vid]);
        await SyncOutbox.add(txn, id: 'ledger_void_$vid', type: 'ledger_void', payload: {'id': vid, 'voidedAt': voidedAt});
      }
    });
  }
}
