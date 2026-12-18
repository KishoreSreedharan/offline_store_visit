import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:local_data_sync/controllers/visit_controller.dart';
import 'package:local_data_sync/models/visit_model.dart';
import 'package:local_data_sync/models/sync_status.dart';

import '../fakes.dart';

void main() {
  late MemoryDao dao;
  late TestSync sync;
  late VisitController controller;
  final day = DateTime(2026, 2, 15, 12);
  Future<int> seed({DateTime? at}) => dao.insert(
    Visit(shopName: 'Market', outcome: 'Closed', createdAt: at ?? day),
  );

  setUp(() {
    dao = MemoryDao();
    sync = TestSync();
    controller = VisitController(
      dao,
      sync,
      network: TestNetwork(),
      now: () => day,
    );
  });
  tearDown(() => controller.dispose());

  test('offline save, retry and retry all wait for reconnect including older visits', () async {
    final network = TestNetwork(connected: false);
    final service = TestSync(onSend: (_) async => true);
    final c = VisitController(dao, service, network: network, now: () => day);
    addTearDown(c.dispose);
    await seed(at: day.subtract(const Duration(days: 1)));
    await c.resume();
    expect(await c.save('Local', 'OK', ''), isTrue);
    await c.retry(2);
    await c.retryAll();
    expect(c.offline, isTrue);
    expect(service.calls, isEmpty);
    expect(dao.rows[2]!.status, SyncStatus.pending);
    expect(dao.rows[2]!.retryCount, 0);
    network.setOnline(true);
    await Future<void>.delayed(Duration.zero);
    expect(service.calls, [1, 2]);
    expect(dao.rows[2]!.status, SyncStatus.synced);
  });

  test('first online save syncs without a manual retry', () async {
    final service = TestSync(onSend: (_) async => true);
    final c = VisitController(dao, service, network: TestNetwork());
    addTearDown(c.dispose);
    await c.save('Market', 'Sale', '');
    await Future<void>.delayed(Duration.zero);
    expect(service.calls, [1]);
    expect(dao.rows[1]!.status, SyncStatus.synced);
    expect(dao.rows[1]!.retryCount, 0);
  });

  test('a disconnect during sync invalidates the acknowledgment', () async {
    final network = TestNetwork();
    final result = Completer<bool>();
    final service = TestSync(onSend: (_) => result.future);
    final c = VisitController(dao, service, network: network);
    addTearDown(c.dispose);
    await c.resume();
    await seed();
    final request = c.retryAll();
    await Future<void>.delayed(Duration.zero);
    network.setOnline(false);
    result.complete(true);
    await request;
    expect(dao.rows[1]!.status, SyncStatus.pending);
    expect(dao.rows[1]!.retryCount, 0);
    network.setOnline(true);
    await Future<void>.delayed(Duration.zero);
    expect(dao.rows[1]!.status, SyncStatus.synced);
    expect(service.calls, [1, 1]);
  });

  test('UT04 empty optional note is stored as null', () async {
    controller.pause();
    expect(await controller.save(' Shop ', ' Sale ', '  '), isTrue);
    expect(dao.rows[1]!.note, isNull);
    expect(dao.rows[1]!.shopName, 'Shop');
  });

  test(
    'UT05 no sync before commit and save does not wait for the response',
    () async {
      final gate = dao.insertGate = Completer<void>();
      final response = Completer<bool>();
      final service = TestSync(onSend: (_) => response.future);
      final c = VisitController(
        dao,
        service,
        network: TestNetwork(),
        now: () => day,
      );
      final save = c.save('K', 'Sold', '');
      await Future<void>.delayed(Duration.zero);
      expect(service.calls, isEmpty);
      gate.complete();
      expect(await save, isTrue);
      await Future<void>.delayed(Duration.zero);
      expect(service.calls, [1]);
      expect(dao.rows[1]!.status, SyncStatus.pending);
      response.complete(true);
      await Future<void>.delayed(Duration.zero);
      c.dispose();
    },
  );

  test('UT06 insert failure skips sync', () async {
    dao.failInsert = true;
    expect(await controller.save('A', 'B', ''), isFalse);
    expect(sync.calls, isEmpty);
    expect(controller.saving, isFalse);
  });

  test('UT07 failure persists retry count', () async {
    final id = await seed();
    await controller.retry(id);
    expect(dao.rows[id]!.retryCount, 1);
    expect(dao.rows[id]!.status, SyncStatus.failed);
  });

  test('UT08 retry succeeds', () async {
    final id = await seed();
    await controller.retry(id);
    await controller.retry(id);
    expect(controller.visits.single.status, SyncStatus.synced);
    expect(dao.rows[id]!.syncedAt, day.toUtc());
  });

  test('UT09 synced visit cannot be sent again', () async {
    final id = await seed();
    await dao.recordSuccess(id, day);
    await controller.retry(id);
    await controller.retryAll();
    expect(sync.calls, isEmpty);
  });

  test(
    'UT10 overlapping requests and a new save join a single sequential queue',
    () async {
      final id = await seed();
      final response = Completer<bool>();
      final service = TestSync(onSend: (_) => response.future);
      final c = VisitController(
        dao,
        service,
        network: TestNetwork(),
        now: () => day,
      );
      final running = c.retry(id);
      await Future<void>.delayed(Duration.zero);
      final batch = c.retryAll();
      final duplicate = c.retry(id);
      await c.save('New', 'Sold', '');
      await Future<void>.delayed(Duration.zero);
      expect(service.calls, [1]);
      response.complete(false);
      await Future.wait([running, batch, duplicate]);
      expect(service.calls, [1, 2]);
      c.dispose();
    },
  );

  test('UT11 thrown request error does not block later visits', () async {
    await seed();
    await seed();
    final service = TestSync(
      onSend: (visit) async {
        if (visit.id == 1) throw Exception('No signal');
        return true;
      },
    );
    final c = VisitController(
      dao,
      service,
      network: TestNetwork(),
      now: () => day,
    );
    await c.retryAll();
    expect(dao.rows[1]!.status, SyncStatus.failed);
    expect(dao.rows[2]!.status, SyncStatus.synced);
    c.dispose();
  });

  testWidgets('UT12 timer retries at 30 seconds', (tester) async {
    await seed();
    await controller.resume();
    await tester.pump(const Duration(seconds: 29));
    expect(sync.calls, [1]);
    await tester.pump(const Duration(seconds: 1));
    expect(sync.calls, [1, 1]);
    controller.pause();
  });

  test('UT13 yesterday stays out of the list but is retried', () async {
    await seed(at: day.subtract(const Duration(days: 1)));
    await controller.resume();
    expect(controller.visits, isEmpty);
    expect(sync.calls, [1]);
  });

  testWidgets('UT14 pause stops timer and resume retries', (tester) async {
    await seed();
    await controller.resume();
    controller.pause();
    await tester.pump(const Duration(minutes: 2));
    expect(sync.calls, [1]);
    await controller.resume();
    expect(sync.calls, [1, 1]);
    controller.pause();
  });

  testWidgets('list refreshes at local midnight', (tester) async {
    var now = DateTime(2026, 2, 15, 23, 59, 59);
    final c = VisitController(
      dao,
      sync,
      network: TestNetwork(),
      now: () => now,
    );
    await seed();
    await c.resume();
    expect(c.visits, hasLength(1));
    now = DateTime(2026, 2, 16);
    await tester.pump(const Duration(seconds: 1));
    expect(c.visits, isEmpty);
    c.dispose();
  });
}
