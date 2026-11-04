import 'package:sqflite/sqflite.dart';
import '../../../domain/entities/commodity.dart';

class CommodityLocalDataSource {
  final Database db;
  CommodityLocalDataSource(this.db);

  Future<void> cacheCommodities(List<Commodity> commodities) async {
    final batch = db.batch();
    for (final c in commodities) {
      batch.insert('commodity_prices', {
        'id': c.id,
        'commodityName': c.name,
        'category': c.category,
        'unit': c.unit,
        'price': c.currentPrice,
        'previousPrice': c.previousPrice,
        'asOf': c.asOf?.toIso8601String(),
        'source': c.source,
        'basis': c.basis,
        'fetchedAt': DateTime.now().toIso8601String(),
      }, conflictAlgorithm: ConflictAlgorithm.replace);
    }
    await batch.commit(noResult: true);
  }

  Future<List<Commodity>> getCommodities() async {
    final rows = await db.query('commodity_prices', orderBy: 'commodityName');
    return rows.map((r) {
      final asOfText = r['asOf'] as String?;
      return Commodity(
        id: r['id'] as String,
        name: (r['commodityName'] as String?) ?? '',
        category: r['category'] as String? ?? '',
        unit: r['unit'] as String? ?? 'per tonne',
        currentPrice: (r['price'] as num?)?.toDouble() ?? 0,
        previousPrice: (r['previousPrice'] as num?)?.toDouble() ?? 0,
        asOf: asOfText == null ? null : DateTime.tryParse(asOfText),
        source: r['source'] as String?,
        basis: r['basis'] as String?,
      );
    }).toList();
  }
}
