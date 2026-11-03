import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:transfarmation/core/data/data_store.dart';
import 'package:transfarmation/core/data/sync_outbox.dart';
import 'package:transfarmation/core/database/sqlite_service.dart';

void main() {
  late Directory dir;
  late Database db;

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() async {
    dir = Directory.systemTemp.createTempSync('data_store_test');
    db = await SqliteService.openAt(p.join(dir.path, 'agrolink.db'));
  });

  tearDown(() async {
    await db.close();
    dir.deleteSync(recursive: true);
  });

  test('sendCommand queues the change and returns its id', () async {
    final store = LocalDataStore(db);
    final id = await store.sendCommand('booking', {'id': 'b1', 'slot': '2026-11-03'});

    final pending = await store.pendingChanges();
    expect(pending.single.id, id);
    expect(pending.single.type, 'booking');
    expect(pending.single.retryCount, 0);
  });

  test('a newer change with the same id replaces the waiting one', () async {
    final store = LocalDataStore(db);
    await store.sendCommand('user_profile', {'name': 'Old'}, id: 'profile_u1');
    await store.sendCommand('user_profile', {'name': 'New'}, id: 'profile_u1');

    final rows = await db.query(SyncOutbox.table);
    expect(rows, hasLength(1));
    expect(jsonDecode(rows.single['payload'] as String)['name'], 'New');
  });

  test('re-queuing clears an earlier failure so it is retried', () async {
    await SyncOutbox.add(db, id: 'x', type: 'booking', payload: {'id': 'x'});
    await db.update(SyncOutbox.table, {'retryCount': 10, 'lastError': 'denied'});

    await SyncOutbox.add(db, id: 'x', type: 'booking', payload: {'id': 'x'});

    final change = (await LocalDataStore(db).pendingChanges()).single;
    expect(change.retryCount, 0);
    expect(change.lastError, isNull);
  });

  test('remove and isQueued', () async {
    await SyncOutbox.add(db, id: 'a', type: 'booking', payload: {});
    await SyncOutbox.add(db, id: 'b', type: 'booking', payload: {});
    expect(await SyncOutbox.isQueued(db, 'a'), isTrue);

    await SyncOutbox.remove(db, ['a']);
    expect(await SyncOutbox.isQueued(db, 'a'), isFalse);
    expect(await SyncOutbox.isQueued(db, 'b'), isTrue);
  });
}
