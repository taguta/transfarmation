import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:transfarmation/core/database/sqlite_service.dart';
import 'package:transfarmation/core/providers/data_providers.dart';
import 'package:transfarmation/features/market_prices/infrastructure/datasource/remote/commodity_firestore.dart';
import 'package:transfarmation/features/market_prices/presentation/providers/market_price_providers.dart';

/// Stands in for the cloud: these tests never reach it.
class _NoCloud implements CommodityRemoteDataSource {
  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError();
}

void main() {
  late Directory dir;
  late Database db;

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() async {
    dir = Directory.systemTemp.createTempSync('refresh_test');
    db = await SqliteService.openAt(p.join(dir.path, 'agrolink.db'));
  });

  tearDown(() async {
    await db.close();
    try {
      dir.deleteSync(recursive: true);
    } catch (_) {}
  });

  test('prices that arrive after the screen first loaded appear without reopening it', () async {
    final c = ProviderContainer(overrides: [
      databaseProvider.overrideWithValue(db),
      commodityRemoteDataSourceProvider.overrideWithValue(_NoCloud()),
    ]);
    addTearDown(c.dispose);

    // The screen opens before the first cloud pull has finished: nothing yet.
    expect(await c.read(commoditiesProvider.future), isEmpty);

    // The cloud pull then writes prices and announces it, as the listener does.
    await db.insert('commodity_prices', {
      'id': 'maize',
      'commodityName': 'Maize',
      'unit': 'per tonne',
      'price': 432.0,
    });
    c.read(syncTickProvider.notifier).modify((n) => n + 1);

    final after = await c.read(commoditiesProvider.future);
    expect(after.map((e) => e.name), ['Maize']);
  });
}
