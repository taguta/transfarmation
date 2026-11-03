import 'dart:convert';

import 'package:sqflite/sqflite.dart';

import '../../domain/entities/farm.dart';

/// The farmer's own farm profile (name, size, method) shown on the profile
/// screen, kept on this device. Separate from Farm Records, which holds the
/// full farm, fields and livestock.
class FarmProfileStore {
  FarmProfileStore(this.db);

  final Database db;

  static const _table = 'farm_profile';
  static const _id = 'farm-001';

  Future<Farm?> load() async {
    final rows = await db.query(_table, where: 'id = ?', whereArgs: [_id], limit: 1);
    if (rows.isEmpty) return null;
    return Farm.fromJson(jsonDecode(rows.first['data'] as String) as Map<String, dynamic>);
  }

  Future<void> save(Farm farm) => db.insert(
    _table,
    {'id': _id, 'data': jsonEncode(farm.toJson())},
    conflictAlgorithm: ConflictAlgorithm.replace,
  );
}
