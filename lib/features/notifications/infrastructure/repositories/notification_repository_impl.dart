import 'package:sqflite/sqflite.dart';
import '../../domain/entities/notification.dart';
import '../../domain/repositories/notification_repository.dart';
import '../datasource/local/notification_sqlite.dart';
import '../datasource/remote/notification_firestore.dart';

class NotificationRepositoryImpl implements NotificationRepository {
  final NotificationLocalDataSource local;
  final NotificationRemoteDataSource remote;
  final Database db;

  NotificationRepositoryImpl(this.local, this.remote, this.db);

  @override
  Future<List<AppNotification>> getNotifications(String userId) async {
    return local.getNotifications();
  }

  @override
  Future<void> markAsRead(String id) async {
    await local.markAsRead(id);
    // Read state stays on this device; nothing is sent to the cloud.
  }

  @override
  Future<void> markAllRead() async {
    await local.markAllRead();
    // Read state stays on this device; nothing is sent to the cloud.
  }

  @override
  Future<void> saveNotifications(List<AppNotification> notifications) async {
    await local.saveNotifications(notifications);
  }
}
