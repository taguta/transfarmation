import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/providers/data_providers.dart';
import '../../../../core/sync/sync_service.dart';
import '../../../../core/providers/value_state.dart';

class SyncQueueItem {
  final String id;
  final String type;
  final int retryCount;
  final DateTime? lastAttemptedAt;
  final String? lastError;

  SyncQueueItem({
    required this.id,
    required this.type,
    required this.retryCount,
    this.lastAttemptedAt,
    this.lastError,
  });

  /// Stopped retrying (too many failures, or a conflict): needs the farmer.
  bool get needsAttention => retryCount >= SyncService.maxRetries;

  factory SyncQueueItem.fromMap(Map<String, dynamic> map) {
    return SyncQueueItem(
      id: map['id'] as String,
      type: map['type'] as String,
      retryCount: map['retryCount'] as int? ?? 0,
      lastAttemptedAt:
          map['lastAttemptedAt'] != null
              ? DateTime.tryParse(map['lastAttemptedAt'] as String)
              : null,
      lastError: map['lastError'] as String?,
    );
  }
}

/// Changes waiting to reach the cloud, fewest retries first.
final syncItemsProvider = FutureProvider<List<SyncQueueItem>>((ref) async {
  ref.watch(syncTickProvider);
  final changes = await ref.watch(dataStoreProvider).pendingChanges();
  return [
    for (final c in changes)
      SyncQueueItem(
        id: c.id,
        type: c.type,
        retryCount: c.retryCount,
        lastAttemptedAt: c.lastAttemptedAt,
        lastError: c.lastError,
      ),
  ];
});

final syncIsRunningProvider = valueStateProvider<bool>(false);
