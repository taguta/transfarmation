import 'package:sqflite/sqflite.dart';
import '../../domain/entities/farming_contract.dart';
import '../../domain/repositories/contract_repository.dart';
import '../datasource/local/contract_sqlite.dart';
import '../datasource/remote/contract_firestore.dart';
import 'package:transfarmation/core/data/sync_outbox.dart';

class ContractRepositoryImpl implements ContractRepository {
  final ContractLocalDataSource local;
  final ContractRemoteDataSource remote;
  final Database db;

  ContractRepositoryImpl(this.local, this.remote, this.db);

  @override
  Future<List<FarmingContract>> getContracts({String? region, String? commodity}) async {
    return local.getContracts();
  }

  @override
  Future<void> applyToContract(String contractId, String farmerId) async {
    await SyncOutbox.add(db, id: '${contractId}_$farmerId', type: 'contract_application', payload: {
        'contractId': contractId,
        'farmerId': farmerId,
      });
  }

  @override
  Future<List<FarmingContract>> getMyContracts(String farmerId) {
    return local.getContracts();
  }
}
