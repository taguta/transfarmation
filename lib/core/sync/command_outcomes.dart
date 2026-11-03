import 'package:sqflite/sqflite.dart';

/// Applies the server's verdict on a command to the local database.
///
/// * `applied`: the local row is marked synced. Until then it shows as
///   waiting, and a later change to it (such as removing it) is not sent.
/// * `rejected`: the change is undone on this phone and a notification tells
///   the farmer why, so what they see matches the server.
///
/// Safe to run again for the same command: both outcomes are idempotent, and
/// the notification is only inserted once.
class CommandOutcomes {
  CommandOutcomes(this.db);

  final Database db;

  static const _tables = {
    'ledger.add': 'ledger_entries',
    'ledger.void': 'ledger_entries',
    'loan.payment': 'loan_payments',
    'savings.contribution': 'savings_transactions',
  };

  /// Commands with no local row to settle; a refusal only needs a notification.
  static const _noLocalRow = {'savings.join'};

  static const _labels = {
    'ledger.add': 'Ledger entry',
    'ledger.void': 'Removing a ledger entry',
    'loan.payment': 'Loan payment',
    'savings.contribution': 'Savings contribution',
    'savings.join': 'Joining the savings group',
  };

  /// Returns true if it changed anything on this phone.
  Future<bool> apply(String cmdId, Map<String, dynamic> command) async {
    final type = command['type'] as String?;
    final status = command['status'] as String?;
    final payload = command['payload'];
    if (type != null && _noLocalRow.contains(type)) {
      return status == 'rejected' ? _notifyRefusal(cmdId, type, command) : false;
    }
    final table = _tables[type];
    if (type == null || table == null || payload is! Map) return false;
    final id = payload['id'];
    if (id is! String) return false;

    switch (status) {
      case 'applied':
        return _applied(type, table, id);
      case 'rejected':
        return _rejected(cmdId, type, table, id, command);
      default:
        return false; // still pending
    }
  }

  Future<bool> _notifyRefusal(String cmdId, String type, Map<String, dynamic> command) async {
    final reason = (command['message'] ?? command['reason'] ?? 'The server did not accept it.');
    final n = await db.insert(
      'notifications',
      {
        'id': 'rej_$cmdId',
        'title': '${_labels[type]} did not work',
        'body': '$reason',
        'type': 'system',
        'timestamp': DateTime.now().toIso8601String(),
        'isRead': 0,
      },
      conflictAlgorithm: ConflictAlgorithm.ignore,
    );
    return n > 0;
  }

  Future<bool> _applied(String type, String table, String id) async {
    // A line removed on this phone after it was sent is still waiting for its
    // own void, so each command only settles the state it created.
    final where = switch (type) {
      'ledger.add' => 'id = ? AND voidedAt IS NULL',
      'ledger.void' => 'id = ? AND voidedAt IS NOT NULL',
      _ => 'id = ?',
    };
    final n = await db.update(table, {'isSynced': 1}, where: where, whereArgs: [id]);
    return n > 0;
  }

  Future<bool> _rejected(
    String cmdId,
    String type,
    String table,
    String id,
    Map<String, dynamic> command,
  ) async {
    var changed = false;
    await db.transaction((txn) async {
      switch (type) {
        case 'ledger.void':
          // The line stays: put it back.
          changed = await txn.update(
                table,
                {'voidedAt': null, 'isSynced': 1},
                where: 'id = ?',
                whereArgs: [id],
              ) >
              0;
        default:
          changed = await txn.delete(table, where: 'id = ?', whereArgs: [id]) > 0;
      }

      final reason = (command['message'] ?? command['reason'] ?? 'The server did not accept it.');
      await txn.insert(
        'notifications',
        {
          'id': 'rej_$cmdId',
          'title': '${_labels[type]} was not saved',
          'body': '$reason',
          'type': 'system',
          'timestamp': DateTime.now().toIso8601String(),
          'isRead': 0,
        },
        conflictAlgorithm: ConflictAlgorithm.ignore,
      );
    });
    return changed;
  }
}
