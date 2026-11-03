import 'package:sqflite/sqflite.dart';

import '../domain/home_model.dart';

/// The home summary kept on this phone, so the home screen has figures offline.
class HomeModelStore {
  HomeModelStore(this.db);

  final Database db;

  static const _table = 'home_model';

  Future<HomeModel?> load(String farmerId) async {
    final rows = await db.query(_table, where: 'farmerId = ?', whereArgs: [farmerId], limit: 1);
    return rows.isEmpty ? null : HomeModel.fromRow(rows.first);
  }

  Future<void> save(String farmerId, HomeModel m) => db.insert(
    _table,
    {
      'farmerId': farmerId,
      'cashInCents': m.cashInCents,
      'cashOutCents': m.cashOutCents,
      'debtCents': m.debtCents,
      'activeLoans': m.activeLoans,
      'entries': m.entries,
      'version': m.version,
      'updatedAt': DateTime.now().toUtc().toIso8601String(),
    },
    conflictAlgorithm: ConflictAlgorithm.replace,
  );

  /// Money changes saved here that the server has not confirmed: ledger lines
  /// and loan payments that are still waiting, or sent but not yet applied.
  Future<int> waitingMoneyChanges(String farmerId) async {
    final ledger = Sqflite.firstIntValue(await db.rawQuery(
      'SELECT COUNT(*) FROM ledger_entries WHERE farmerId = ? AND isSynced = 0',
      [farmerId],
    ));
    final payments = Sqflite.firstIntValue(await db.rawQuery(
      'SELECT COUNT(*) FROM loan_payments WHERE farmerId = ? AND isSynced = 0',
      [farmerId],
    ));
    return (ledger ?? 0) + (payments ?? 0);
  }
}
