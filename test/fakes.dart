import 'dart:async';

import 'package:local_data_sync/services/network_status.dart';

import 'package:local_data_sync/database/visit_dao.dart';
import 'package:local_data_sync/models/sync_status.dart';
import 'package:local_data_sync/models/visit_model.dart';
import 'package:local_data_sync/services/sync_service.dart';
import 'package:local_data_sync/utils/date_utils.dart';

class TestNetwork implements NetworkStatus {
  TestNetwork({this.connected = true});
  bool connected;
  final updates = StreamController<bool>.broadcast(sync: true);

  void setOnline(bool value) {
    connected = value;
    updates.add(value);
  }

  @override
  Stream<bool> get changes => updates.stream;
  @override
  Future<bool> online() async => connected;
}

class MemoryDao implements VisitDao {
  final rows = <int, Visit>{};
  bool failInsert = false;
  bool failLoad = false;
  Completer<void>? insertGate;

  @override
  Future<int> insert(Visit visit) async {
    if (failInsert) throw StateError('Disk full');
    if (insertGate != null) await insertGate!.future;
    final id = rows.length + 1;
    rows[id] = Visit.fromMap({...visit.toMap(), 'id': id});
    return id;
  }

  @override
  Future<List<Visit>> forDay(DateTime day) async {
    if (failLoad) throw StateError('Read failed');
    return rows.values
        .where((row) => localMidnight(row.createdAt) == localMidnight(day))
        .toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
  }

  @override
  Future<List<int>> outstandingIds() async => rows.values
      .where((v) => v.status != SyncStatus.synced)
      .map((v) => v.id!)
      .toList();

  @override
  Future<Visit?> outstandingVisit(int id) async =>
      rows[id]?.status == SyncStatus.synced ? null : rows[id];

  @override
  Future<void> recordFailure(int id) async {
    rows[id] = Visit.fromMap({
      ...rows[id]!.toMap(),
      'sync_status': 'failed',
      'retry_count': rows[id]!.retryCount + 1,
    });
  }

  @override
  Future<void> recordSuccess(int id, DateTime time) async {
    rows[id] = Visit.fromMap({
      ...rows[id]!.toMap(),
      'sync_status': 'synced',
      'synced_at': time.millisecondsSinceEpoch,
    });
  }
}

class TestSync implements SyncService {
  TestSync({this.onSend});
  final Future<bool> Function(Visit)? onSend;
  final calls = <int>[];

  @override
  Future<bool> syncVisit(Visit visit) async {
    calls.add(visit.id!);
    if (onSend != null) return onSend!(visit);
    return visit.retryCount > 0;
  }
}
