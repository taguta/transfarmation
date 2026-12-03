import 'package:sqflite/sqflite.dart';
import '../../../farm/domain/farmer_readiness.dart';
import '../../domain/entities/farm.dart';
import '../../domain/repositories/farm_repository.dart';
import '../datasource/local/farm_sqlite.dart';
import '../datasource/remote/farm_firestore.dart';
import 'package:transfarmation/core/data/sync_outbox.dart';

class FarmRepositoryImpl implements FarmRepository {
  final FarmLocalDataSource local;
  final FarmRemoteDataSource remote;
  final Database db;

  FarmRepositoryImpl(this.local, this.remote, this.db);

  @override
  Future<void> saveFarm(Farm farm) async {
    await local.saveFarm(farm);
    await SyncOutbox.add(db, id: farm.id, type: 'farm', payload: {
        'id': farm.id,
        'name': farm.name,
        'farmerId': farm.farmerId,
        'totalHectares': farm.totalHectares,
        'region': farm.region,
      });
  }

  @override
  Future<List<Farm>> getFarms(String farmerId) => local.getFarms(farmerId);

  @override
  Future<void> deleteFarm(String farmId) => local.deleteFarm(farmId);

  @override
  Future<void> setLandTenure(String farmId, LandTenure tenure) async {
    await local.setLandTenure(farmId, tenure);
    // The push reads the whole farm from the phone, so the id is enough.
    await SyncOutbox.add(db, id: farmId, type: 'farm', payload: {'id': farmId});
  }

  @override
  Future<void> saveField(String farmId, FarmField field) async {
    await local.saveField(farmId, field);
    await SyncOutbox.add(db, id: field.id, type: 'farm_field', payload: {
        'farmId': farmId,
        'id': field.id,
        'name': field.name,
        'hectares': field.hectares,
        'currentCrop': field.currentCrop,
        'season': field.season,
        'status': field.status,
        'yieldTonnes': field.yieldTonnes,
      });
  }

  @override
  Future<void> saveLivestock(String farmId, LivestockRecord record) async {
    await local.saveLivestock(farmId, record);
    await SyncOutbox.add(db, id: record.id, type: 'livestock', payload: {
        'farmId': farmId,
        'id': record.id,
        'type': record.type,
        'tagNumber': record.tagNumber,
        'name': record.name,
        'breed': record.breed,
        'sex': record.sex,
        'dateOfBirth': record.dateOfBirth?.toIso8601String(),
        'weight': record.weight,
        'status': record.status,
      });
  }
}

