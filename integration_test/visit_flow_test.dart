import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:local_data_sync/app.dart';
import 'package:local_data_sync/controllers/visit_controller.dart';
import 'package:local_data_sync/database/database_helper.dart';
import 'package:local_data_sync/database/visit_dao.dart';
import 'package:local_data_sync/models/sync_status.dart';
import 'package:local_data_sync/models/visit_model.dart';
import 'package:local_data_sync/services/fake_sync_service.dart';
import 'package:local_data_sync/services/sync_service.dart';
import 'package:provider/provider.dart';
import 'package:sqflite/sqflite.dart';

import '../test/fakes.dart';

class _InterruptedSync implements SyncService {
  final started = Completer<void>();
  final response = Completer<bool>();

  @override
  Future<bool> syncVisit(Visit visit) {
    started.complete();
    return response.future;
  }
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  final day = DateTime(2026, 2, 16, 12);
  const stub = FakeSyncService(delay: Duration.zero);
  late DatabaseHelper db;
  late VisitDao dao;

  Future<int> insert({String shop = 'Corner Store', DateTime? at}) =>
      dao.insert(
        Visit(shopName: shop, outcome: 'Order placed', createdAt: at ?? day),
      );

  setUp(() {
    db = DatabaseHelper(
      name: 'test_${DateTime.now().microsecondsSinceEpoch}.db',
    );
    dao = VisitDao(db);
  });

  tearDown(() async {
    await db.close();
    await deleteDatabase(db.name);
  });

  testWidgets('photo copy survives cache cleanup, sync and database restart', (
    _,
  ) async {
    final temp = File('${Directory.systemTemp.path}/${db.name}.jpg');
    final bytes = [255, 216, 10, 20, 30, 255, 217];
    await temp.writeAsBytes(bytes);
    final id = await dao.insert(
      Visit(
        shopName: 'Market',
        outcome: 'Sold',
        createdAt: day,
        photoPath: temp.path,
      ),
    );
    await temp.delete();
    final stored = (await dao.outstandingVisit(id))!.photoPath!;
    expect(stored, isNot(temp.path));
    final controller = VisitController(
      dao,
      stub,
      network: TestNetwork(),
      now: () => day,
    );
    await controller.retryAll();
    controller.dispose();
    await db.close();
    final visit = (await dao.forDay(day)).single;
    expect(visit.status, SyncStatus.synced);
    expect(visit.photoPath, stored);
    expect(await File(stored).readAsBytes(), bytes);
    await File(stored).delete();
    await File(stored).parent.delete();
  });

  testWidgets('missing photo prevents partial visit insert', (_) async {
    final missing = '${Directory.systemTemp.path}/${db.name}.jpg';
    await expectLater(
      dao.insert(
        Visit(
          shopName: 'A',
          outcome: 'Sold',
          createdAt: day,
          photoPath: missing,
        ),
      ),
      throwsA(isA<FileSystemException>()),
    );
    expect(await dao.forDay(day), isEmpty);
    final folder = Directory('${(await db.database).path}.photos');
    expect(await folder.list().toList(), isEmpty);
    await folder.delete();
  });

  testWidgets('version 1 visit and retry count survive the photo upgrade', (
    _,
  ) async {
    final legacy = await openDatabase(
      db.name,
      version: 1,
      onCreate: (db, version) async {
        await db.execute(
          'CREATE TABLE visits (id INTEGER PRIMARY KEY,shop_name TEXT,outcome TEXT,note TEXT,created_at INTEGER,sync_status TEXT,retry_count INTEGER,synced_at INTEGER)',
        );
      },
    );
    await legacy.insert('visits', {
      'shop_name': 'Existing',
      'outcome': 'Sold',
      'created_at': day.millisecondsSinceEpoch,
      'sync_status': 'failed',
      'retry_count': 1,
    });
    await legacy.close();
    final previous = (await dao.forDay(day)).single;
    expect(previous.shopName, 'Existing');
    expect(previous.photoPath, isNull);
    expect(previous.retryCount, 1);
    expect((await db.database).getVersion(), completion(2));
    await insert();
    expect(await dao.forDay(day), hasLength(2));
  });

  testWidgets('IT01 SQLite survives reopening', (_) async {
    final id = await insert();
    await db.close();
    expect((await dao.outstandingVisit(id))!.shopName, 'Corner Store');
  });

  testWidgets(
    'IT02 multiple visits retained and tied timestamps sorted by ID',
    (_) async {
      await insert();
      await insert(shop: "John's Market");
      await db.close();
      expect((await dao.forDay(day)).map((v) => v.shopName), [
        "John's Market",
        'Corner Store',
      ]);
    },
  );

  testWidgets('IT03 recreate app and recover failed visit at launch', (
    tester,
  ) async {
    final id = await insert();
    await dao.recordFailure(id);
    await db.close();
    expect((await dao.outstandingVisit(id))!.retryCount, 1);
    await tester.pumpWidget(
      ChangeNotifierProvider(
        create: (_) =>
            VisitController(dao, stub, network: TestNetwork(), now: () => day),
        child: const VisitApp(),
      ),
    );
    for (
      var i = 0;
      i < 60 && find.byIcon(Icons.cloud_done_outlined).evaluate().isEmpty;
      i++
    ) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.text('Corner Store'), findsOneWidget);
    expect(find.byIcon(Icons.cloud_done_outlined), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('IT04 synced status persists after reopening', (_) async {
    await insert();
    final controller = VisitController(
      dao,
      stub,
      network: TestNetwork(),
      now: () => day,
    );
    await controller.retryAll();
    controller.dispose();
    await db.close();
    final row = (await dao.forDay(day)).single;
    expect(row.status, SyncStatus.synced);
    expect(row.syncedAt, day.toUtc());
    expect(await dao.outstandingIds(), isEmpty);
  });

  testWidgets(
    'IT05 local day includes midnight and excludes both adjacent dates',
    (_) async {
      await insert(at: DateTime(2026, 2, 15, 23, 59, 59, 999));
      final midnight = await insert(at: DateTime(2026, 2, 16));
      await insert(at: DateTime(2026, 2, 17));
      expect((await dao.forDay(day)).single.id, midnight);
      expect(await dao.outstandingIds(), hasLength(3));
    },
  );

  testWidgets('IT06 interrupted request stays eligible after reopening', (
    _,
  ) async {
    final id = await insert();
    final interrupted = _InterruptedSync();
    final controller = VisitController(
      dao,
      interrupted,
      network: TestNetwork(),
    );
    final running = controller.retryAll();
    await interrupted.started.future;
    controller.dispose();
    await db.close();
    interrupted.response.complete(true);
    await running;
    expect((await dao.outstandingVisit(id))!.status, SyncStatus.pending);
  });
}
