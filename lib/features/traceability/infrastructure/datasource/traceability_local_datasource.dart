import 'dart:math';
import 'package:sqflite/sqflite.dart';
import '../../domain/entities/traceability_batch.dart';

abstract class TraceabilityLocalDataSource {
  Future<List<TraceabilityBatch>> getHarvestBatches();
}

class TraceabilityLocalDataSourceImpl implements TraceabilityLocalDataSource {
  final Database db;
  TraceabilityLocalDataSourceImpl(this.db);

  /// One batch per field the farmer has marked as harvested. Only what is
  /// actually stored is shown: there is no harvest date or grade on a field, so
  /// those are left empty rather than made up.
  @override
  Future<List<TraceabilityBatch>> getHarvestBatches() async {
    final result = await db.rawQuery('''
      SELECT
        f.id as fieldId,
        f.currentCrop as crop,
        f.yieldTonnes as weight,
        farm.name as farmName
      FROM farm_fields f
      JOIN farms farm ON f.farmId = farm.id
      WHERE f.status = 'harvested' AND f.currentCrop IS NOT NULL AND f.currentCrop != ''
      ORDER BY farm.name, f.name
    ''');

    String head(Object? v, int n) {
      final s = v.toString();
      return s.substring(0, min(n, s.length)).toUpperCase();
    }

    return result.map((row) => TraceabilityBatch(
      id: 'BATCH-${head(row['fieldId'], 8)}-${head(row['crop'], 3)}',
      crop: row['crop'] as String,
      weightTonnes: (row['weight'] as num?)?.toDouble(),
      farmName: row['farmName'] as String,
    )).toList();
  }
}
