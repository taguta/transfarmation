import 'package:sqflite/sqflite.dart';
import '../../domain/entities/savings_group.dart';
import '../../domain/repositories/savings_repository.dart';
import '../datasource/local/savings_sqlite.dart';
import '../datasource/remote/savings_firestore.dart';
import 'package:transfarmation/core/data/sync_outbox.dart';

class SavingsRepositoryImpl implements SavingsRepository {
  final SavingsLocalDataSource local;
  final SavingsRemoteDataSource remote;
  final Database db;

  SavingsRepositoryImpl(this.local, this.remote, this.db);

  @override
  Future<List<SavingsGroup>> getGroups(String farmerId) async {
    return local.getGroups();
  }

  @override
  Future<void> joinGroup(String groupId, String farmerId) async {
    // A request: the server checks the group exists and enrols the caller.
    // Each request gets its own id, so asking again after a refusal is sent.
    final requestId = 'join_${groupId}_${DateTime.now().millisecondsSinceEpoch}';
    await SyncOutbox.add(db, id: requestId, type: 'savings_group_join', payload: {'groupId': groupId});
  }

  @override
  Future<void> recordTransaction(SavingsTransaction transaction) async {
    await local.saveTransaction(transaction);
    await SyncOutbox.add(db, id: transaction.id, type: 'savings_transaction', payload: {
        'id': transaction.id,
        'groupId': transaction.groupId,
        'memberId': transaction.memberId,
        'memberName': transaction.memberName,
        'type': transaction.type,
        'amount': transaction.amount,
        'date': transaction.date.toIso8601String(),
      });
  }

  @override
  Future<List<SavingsTransaction>> getTransactions(String groupId) {
    return local.getTransactions(groupId);
  }
}

