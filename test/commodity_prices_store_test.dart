import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:transfarmation/core/database/sqlite_service.dart';
import 'package:transfarmation/features/market_prices/domain/entities/commodity.dart';
import 'package:transfarmation/features/market_prices/infrastructure/datasource/local/commodity_sqlite.dart';

void main() {
  late Directory dir;
  late Database db;

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() async {
    dir = Directory.systemTemp.createTempSync('price_test');
    db = await SqliteService.openAt(p.join(dir.path, 'agrolink.db'));
  });

  tearDown(() async {
    await db.close();
    try {
      dir.deleteSync(recursive: true);
    } catch (_) {}
  });

  test('a price written the way cloud sync writes it can be read back with its date and source', () async {
    // The same columns the cloud listener fills (see firestore_listener).
    await db.insert('commodity_prices', {
      'id': 'maize',
      'commodityName': 'Maize',
      'category': 'grain',
      'unit': 'per tonne',
      'price': 432.0,
      'previousPrice': 364.75,
      'asOf': '2026-09-10T00:00:00.000Z',
      'source': 'Grain Marketing Board',
      'basis': 'GMB producer price, 2026/27 season',
      'fetchedAt': '2026-11-04T08:00:00.000',
    });

    final list = await CommodityLocalDataSource(db).getCommodities();
    expect(list, hasLength(1));
    final c = list.single;
    expect(c.name, 'Maize');
    expect(c.currentPrice, 432.0);
    expect(c.previousPrice, 364.75);
    expect(c.unit, 'per tonne');
    expect(c.asOf, DateTime.utc(2026, 9, 10));
    expect(c.source, 'Grain Marketing Board');
    expect(c.basis, 'GMB producer price, 2026/27 season');
  });

  test('a price with no earlier price or date still reads without error', () async {
    await db.insert('commodity_prices', {
      'id': 'tomatoes',
      'commodityName': 'Tomatoes',
      'unit': 'per 9 kg box',
      'price': 6.0,
      'previousPrice': 0.0,
    });
    final c = (await CommodityLocalDataSource(db).getCommodities()).single;
    expect(c.asOf, isNull);
    expect(c.previousPrice, 0);
    expect(c.changePercent, 0);
  });

  test('caching prices uses the table\'s real column names', () async {
    final ds = CommodityLocalDataSource(db);
    await ds.cacheCommodities([
      Commodity(
        id: 'wheat',
        name: 'Wheat',
        category: 'grain',
        unit: 'per tonne',
        currentPrice: 524.56,
        previousPrice: 451.35,
        asOf: DateTime.utc(2026, 4, 30),
        source: 'Government of Zimbabwe',
        basis: 'Producer price',
      ),
    ]);
    final c = (await ds.getCommodities()).single;
    expect(c.name, 'Wheat');
    expect(c.currentPrice, 524.56);
    expect(c.asOf, DateTime.utc(2026, 4, 30));
  });

  test('prices are listed by name', () async {
    for (final n in ['Wheat', 'Maize', 'Cotton']) {
      await db.insert('commodity_prices', {'id': n, 'commodityName': n, 'price': 1.0});
    }
    final names = (await CommodityLocalDataSource(db).getCommodities()).map((c) => c.name).toList();
    expect(names, ['Cotton', 'Maize', 'Wheat']);
  });
}
