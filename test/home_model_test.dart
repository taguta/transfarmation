import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:transfarmation/core/account/local_data_cleaner.dart';
import 'package:transfarmation/core/database/sqlite_service.dart';
import 'package:transfarmation/core/sync/command_outcomes.dart';
import 'package:transfarmation/features/home/domain/home_model.dart';
import 'package:transfarmation/features/home/infrastructure/home_model_store.dart';
import 'package:transfarmation/features/ledger/domain/entities/ledger_entry.dart';
import 'package:transfarmation/features/ledger/infrastructure/repositories/ledger_repository.dart';

const _model = HomeModel(
  cashInCents: 150050,
  cashOutCents: 40025,
  debtCents: 99900,
  activeLoans: 2,
  entries: 7,
  version: 3,
);

void main() {
  group('HomeModel', () {
    test('turns cents into dollars', () {
      expect(_model.balance, closeTo(1100.25, 1e-9));
      expect(_model.owed, closeTo(999.00, 1e-9));
    });

    test('reads the server document', () {
      final m = HomeModel.fromDoc({
        'tiles': {
          'cashInCents': 150050, 'cashOutCents': 40025, 'debtCents': 99900,
          'activeLoans': 2, 'entries': 7,
        },
        'version': 3,
      })!;
      expect(m.cashInCents, 150050);
      expect(m.activeLoans, 2);
      expect(m.version, 3);
    });

    test('a document with no tiles yet is not a model', () {
      expect(HomeModel.fromDoc({'version': 1}), isNull);
      expect(HomeModel.fromDoc({}), isNull);
    });

    test('missing numbers count as zero', () {
      final m = HomeModel.fromDoc({'tiles': {'cashInCents': 500}})!;
      expect(m.cashOutCents, 0);
      expect(m.debtCents, 0);
    });
  });

  group('resolveHomeFigures', () {
    test('nothing waiting: the server figures are shown', () {
      final f = resolveHomeFigures(
        model: _model, waitingChanges: 0, localBalance: 5, localOwed: 6,
      );
      expect(f.fromServer, isTrue);
      expect(f.balance, closeTo(1100.25, 1e-9));
      expect(f.owed, closeTo(999.00, 1e-9));
    });

    test('changes waiting: the phone figures are shown, so offline entries count', () {
      final f = resolveHomeFigures(
        model: _model, waitingChanges: 2, localBalance: 1150.25, localOwed: 949,
      );
      expect(f.fromServer, isFalse);
      expect(f.balance, 1150.25);
      expect(f.waiting, 2);
    });

    test('no server summary yet: the phone figures are shown', () {
      final f = resolveHomeFigures(
        model: null, waitingChanges: 0, localBalance: 20, localOwed: 0,
      );
      expect(f.fromServer, isFalse);
      expect(f.balance, 20);
    });

    test('a new phone: an empty local ledger still shows the server balance', () {
      final f = resolveHomeFigures(
        model: _model, waitingChanges: 0, localBalance: null, localOwed: 0,
      );
      expect(f.balance, closeTo(1100.25, 1e-9));
      expect(f.owed, closeTo(999.00, 1e-9));
    });

    test('a server summary with no entries has no balance to show', () {
      const empty = HomeModel(
        cashInCents: 0, cashOutCents: 0, debtCents: 0, activeLoans: 0, entries: 0, version: 1,
      );
      final f = resolveHomeFigures(
        model: empty, waitingChanges: 0, localBalance: null, localOwed: 0,
      );
      expect(f.balance, isNull);
    });
  });

  group('HomeModelStore', () {
    late Directory dir;
    late Database db;
    late HomeModelStore store;

    setUpAll(() {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
    });

    setUp(() async {
      dir = Directory.systemTemp.createTempSync('home_model_test');
      db = await SqliteService.openAt(p.join(dir.path, 'agrolink.db'));
      store = HomeModelStore(db);
    });

    tearDown(() async {
      await db.close();
      dir.deleteSync(recursive: true);
    });

    LedgerEntry entry(String id) => LedgerEntry(
      id: id, farmerId: 'f1', type: LedgerType.income, category: 'Crop sales',
      amount: 10, note: '', date: DateTime(2026, 11, 1),
    );

    test('saves and loads a summary, and replaces it on the next version', () async {
      expect(await store.load('f1'), isNull);
      await store.save('f1', _model);
      expect((await store.load('f1'))!.cashInCents, 150050);

      await store.save('f1', const HomeModel(
        cashInCents: 1, cashOutCents: 2, debtCents: 3, activeLoans: 0, entries: 1, version: 4,
      ));
      final back = (await store.load('f1'))!;
      expect(back.version, 4);
      expect(back.debtCents, 3);
    });

    test('one farmer never sees another farmer\'s summary', () async {
      await store.save('f1', _model);
      expect(await store.load('f2'), isNull);
    });

    test('waiting changes count unconfirmed ledger lines and payments, until applied', () async {
      expect(await store.waitingMoneyChanges('f1'), 0);

      await LedgerRepository(db).addEntry(entry('e1'));
      await db.insert('loan_payments', {
        'id': 'p1', 'loanId': 'l1', 'farmerId': 'f1', 'amount': 5,
        'date': '2026-11-01', 'isSynced': 0,
      });
      expect(await store.waitingMoneyChanges('f1'), 2);
      expect(await store.waitingMoneyChanges('f2'), 0);

      final outcomes = CommandOutcomes(db);
      await outcomes.apply('ledger_e1', {'type': 'ledger.add', 'status': 'applied', 'payload': {'id': 'e1'}});
      await outcomes.apply('p1', {'type': 'loan.payment', 'status': 'applied', 'payload': {'id': 'p1'}});
      expect(await store.waitingMoneyChanges('f1'), 0);
    });

    test('the summary is removed when the farmer\'s data is cleared from the phone', () async {
      await store.save('f1', _model);
      await LocalDataCleaner(db).clearUserData();
      expect(await store.load('f1'), isNull);
    });
  });
}
