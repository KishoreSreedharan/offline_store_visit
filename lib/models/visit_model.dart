import 'sync_status.dart';

class Visit {
  const Visit({
    this.id,
    required this.shopName,
    required this.outcome,
    this.note,
    this.photoPath,
    required this.createdAt,
    this.status = SyncStatus.pending,
    this.retryCount = 0,
    this.syncedAt,
  });

  final int? id;
  final String shopName;
  final String outcome;
  final String? note;
  final String? photoPath;
  final DateTime createdAt;
  final SyncStatus status;
  final int retryCount;
  final DateTime? syncedAt;

  Map<String, Object?> toMap() => {
    if (id != null) 'id': id,
    'shop_name': shopName,
    'outcome': outcome,
    'note': note,
    'photo_path': photoPath,
    'created_at': createdAt.millisecondsSinceEpoch,
    'sync_status': status.name,
    'retry_count': retryCount,
    'synced_at': syncedAt?.millisecondsSinceEpoch,
  };

  factory Visit.fromMap(Map<String, Object?> row) {
    DateTime fromEpoch(int ms) =>
        DateTime.fromMillisecondsSinceEpoch(ms, isUtc: true);
    final synced = row['synced_at'] as int?;
    return Visit(
      id: row['id'] as int?,
      shopName: row['shop_name'] as String,
      outcome: row['outcome'] as String,
      note: row['note'] as String?,
      photoPath: row['photo_path'] as String?,
      createdAt: fromEpoch(row['created_at'] as int),
      status: SyncStatus.values.byName(row['sync_status'] as String),
      retryCount: row['retry_count'] as int,
      syncedAt: synced == null ? null : fromEpoch(synced),
    );
  }
}
