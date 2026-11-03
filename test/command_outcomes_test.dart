import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:transfarmation/core/database/sqlite_service.dart';
import 'package:transfarmation/core/sync/command_outcomes.dart';
import 'package:transfarmation/core/sync/command_types.dart';
import 'package:transfarmation/features/ledger/domain/entities/ledger_entry.dart';
import 'package:transfarmation/features/ledger/infrastructure/repositories/ledger_repository.dart';

void main() {
  late Directory dir;
  late Database db;
  late CommandOutcomes outcomes;

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() async {
    dir = Directory.systemTemp.createTempSync('command_outcomes_test');
    db = await SqliteService.openAt(p.join(dir.path, 'agrolink.db'));
    outcomes = CommandOutcomes(db);
  });

  tearDown(() async {
    await db.close();
    dir.deleteSync(recursive: true);
  });

  LedgerEntry entry(String id) => LedgerEntry(
    id: id, farmerId: 'f1', type: LedgerType.income, category: 'Crop sales',
    amount: 100, note: '', date: DateTime(2026, 11, 1),
  );

  Map<String, dynamic> command(String type, String status, Map<String, dynamic> payload,
          {String? message}) =>
      {'type': type, 'status': status, 'payload': payload, if (message != null) 'message': message};

  test('commandPayload drops fields the server decides itself', () {
    final body = commandPayload({
      'id': 'e1', 'farmerId': 'attacker', 'memberId': 'attacker', 'amount': 5,
      'isConfirmed': true, 'isSynced': 1, 'updatedAt': 'x', 'voidedAt': 'x', 'note': 'ok',
    });
    expect(body, {'id': 'e1', 'amount': 5, 'note': 'ok'});
  });

  test('every command type maps to a server command', () {
    expect(commandTypeFor['ledger_entry'], 'ledger.add');
    expect(commandTypeFor['ledger_void'], 'ledger.void');
    expect(commandTypeFor['loan_payment'], 'loan.payment');
    expect(commandTypeFor['savings_transaction'], 'savings.contribution');
    expect(isCommandType('diagnosis'), isFalse);
  });

  test('applied: the ledger line is marked synced and nothing else changes', () async {
    final repo = LedgerRepository(db);
    await repo.addEntry(entry('e1'));
    expect((await db.query('ledger_entries')).single['isSynced'], 0);

    final changed = await outcomes.apply('ledger_e1', command('ledger.add', 'applied', {'id': 'e1'}));

    expect(changed, isTrue);
    expect((await db.query('ledger_entries')).single['isSynced'], 1);
    expect(await db.query('notifications'), isEmpty);
  });

  test('applied add does not hide a removal that is still waiting', () async {
    final repo = LedgerRepository(db);
    await repo.addEntry(entry('e1'));
    // The farmer removes it after it was sent but before the server answered.
    await db.update('ledger_entries', {'isSynced': 1});
    await repo.deleteEntry('e1');
    expect((await db.query('ledger_entries')).single['isSynced'], 0);

    await outcomes.apply('ledger_e1', command('ledger.add', 'applied', {'id': 'e1'}));

    final row = (await db.query('ledger_entries')).single;
    expect(row['voidedAt'], isNotNull);
    expect(row['isSynced'], 0, reason: 'the void has not been applied yet');
    await outcomes.apply('ledger_void_e1', command('ledger.void', 'applied', {'id': 'e1'}));
    expect((await db.query('ledger_entries')).single['isSynced'], 1);
  });

  test('rejected add: the line is removed locally and the farmer is told why', () async {
    await LedgerRepository(db).addEntry(entry('e1'));

    await outcomes.apply(
      'ledger_e1',
      command('ledger.add', 'rejected', {'id': 'e1'}, message: 'amount must be more than zero.'),
    );

    expect(await db.query('ledger_entries'), isEmpty);
    final note = (await db.query('notifications')).single;
    expect(note['id'], 'rej_ledger_e1');
    expect(note['title'], 'Ledger entry was not saved');
    expect(note['body'], 'amount must be more than zero.');
    expect(note['isRead'], 0);
  });

  test('rejected void: the line comes back', () async {
    final repo = LedgerRepository(db);
    await repo.addEntry(entry('e1'));
    await db.update('ledger_entries', {'isSynced': 1});
    await repo.deleteEntry('e1');
    expect(await repo.getEntries(), isEmpty);

    await outcomes.apply('ledger_void_e1', command('ledger.void', 'rejected', {'id': 'e1'}));

    expect(await repo.getEntries(), hasLength(1));
    expect((await db.query('ledger_entries')).single['isSynced'], 1);
  });

  test('rejected loan payment and savings contribution are removed locally', () async {
    await db.insert('loan_payments', {
      'id': 'p1', 'loanId': 'l1', 'farmerId': 'f1', 'amount': 50,
      'date': '2026-11-01', 'isSynced': 0,
    });
    await db.insert('savings_transactions', {
      'id': 's1', 'groupId': 'g1', 'memberId': 'f1', 'memberName': 'T', 'type': 'contribution',
      'amount': 20, 'date': '2026-11-01', 'isConfirmed': 0, 'isSynced': 0,
    });

    await outcomes.apply('p1', command('loan.payment', 'rejected', {'id': 'p1'}, message: 'x'));
    await outcomes.apply('s1', command('savings.contribution', 'rejected', {'id': 's1'}, message: 'y'));

    expect(await db.query('loan_payments'), isEmpty);
    expect(await db.query('savings_transactions'), isEmpty);
    expect(await db.query('notifications'), hasLength(2));
  });

  test('running the same verdict twice is harmless and tells the farmer once', () async {
    await LedgerRepository(db).addEntry(entry('e1'));
    final c = command('ledger.add', 'rejected', {'id': 'e1'}, message: 'no');

    await outcomes.apply('ledger_e1', c);
    await db.update('notifications', {'isRead': 1});
    await outcomes.apply('ledger_e1', c);

    final notes = await db.query('notifications');
    expect(notes, hasLength(1));
    expect(notes.single['isRead'], 1, reason: 'a re-read must not mark it unread again');
  });

  test('a command that is still pending, or unknown, changes nothing', () async {
    await LedgerRepository(db).addEntry(entry('e1'));
    expect(await outcomes.apply('a', command('ledger.add', 'pending', {'id': 'e1'})), isFalse);
    expect(await outcomes.apply('b', command('mystery', 'applied', {'id': 'e1'})), isFalse);
    expect(await outcomes.apply('c', {'type': 'ledger.add', 'status': 'applied'}), isFalse);
    expect((await db.query('ledger_entries')).single['isSynced'], 0);
  });

  test('a refused join only tells the farmer; an accepted one changes nothing', () async {
    final join = {'groupId': 'g1'};
    expect(await outcomes.apply('join_g1_1', command('savings.join', 'applied', join)), isFalse);
    expect(await db.query('notifications'), isEmpty);

    expect(
      await outcomes.apply('join_g1_2',
          command('savings.join', 'rejected', join, message: 'That savings group was not found.')),
      isTrue,
    );
    final notes = await db.query('notifications');
    expect(notes, hasLength(1));
    expect(notes.single['body'], 'That savings group was not found.');

    // Running the same verdict again adds nothing.
    await outcomes.apply('join_g1_2', command('savings.join', 'rejected', join));
    expect(await db.query('notifications'), hasLength(1));
  });

  test('savings joins are sent as commands', () {
    expect(commandTypeFor['savings_group_join'], 'savings.join');
    expect(commandPayload({'groupId': 'g1', 'farmerId': 'x'}), {'groupId': 'g1'});
  });
}
