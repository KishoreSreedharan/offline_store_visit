import 'dart:async';
import 'dart:io';

import 'package:image_picker/image_picker.dart';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:local_data_sync/app.dart';
import 'package:local_data_sync/controllers/visit_controller.dart';
import 'package:local_data_sync/models/visit_model.dart';
import 'package:local_data_sync/routes/app_routes.dart';
import 'package:local_data_sync/services/shop_photo.dart';
import 'package:local_data_sync/views/log_visit_screen.dart';
import 'package:provider/provider.dart';

import '../fakes.dart';

class CancelPicker extends ShopPhoto {
  ImageSource? selected;
  @override
  Future<File?> pick(ImageSource source) async {
    selected = source;
    return null;
  }
}

void main() {
  late CancelPicker picker;
  late TestNetwork network;
  late MemoryDao dao;
  late TestSync sync;
  final now = DateTime(2026, 2, 15, 12);

  setUp(() {
    dao = MemoryDao();
    picker = CancelPicker();
    network = TestNetwork();
    sync = TestSync();
  });

  Future<void> open(WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      ChangeNotifierProvider(
        create: (_) =>
            VisitController(dao, sync, network: network, now: () => now),
        child: VisitApp(photos: picker),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> form(WidgetTester tester) async {
    await open(tester);
    await tester.tap(find.text('Log Visit'));
    await tester.pumpAndSettle();
  }

  Future<void> fill(WidgetTester tester) async {
    await form(tester);
    await tester.enterText(find.byType(TextFormField).first, 'Corner Store');
    await tester.enterText(find.byType(TextFormField).at(1), 'Order placed');
  }

  Future<int> seed(String name, {int minutesAgo = 0}) => dao.insert(
    Visit(
      shopName: name,
      outcome: 'Follow up',
      createdAt: now.subtract(Duration(minutes: minutesAgo)),
    ),
  );

  testWidgets(
    'cancelling camera preserves draft and permits a photo-free save',
    (tester) async {
      await fill(tester);
      await tester.tap(find.text('Add photo'));
      await tester.pumpAndSettle();
      expect(find.text('Choose from gallery'), findsOneWidget);
      await tester.tap(find.text('Take photo'));
      await tester.pumpAndSettle();
      expect(picker.selected, ImageSource.camera);
      expect(find.text('Corner Store'), findsOneWidget);
      await tester.tap(find.text('Save Visit'));
      await tester.pumpAndSettle();
      expect(dao.rows.values.single.photoPath, isNull);
    },
  );

  testWidgets('offline banner disables both retry buttons until reconnect', (
    tester,
  ) async {
    network.connected = false;
    await seed('Waiting');
    await open(tester);
    expect(find.text('Offline'), findsOneWidget);
    await tester.tap(find.text('Retry'));
    await tester.tap(find.byTooltip('Retry All'));
    await tester.pumpAndSettle();
    expect(sync.calls, isEmpty);
    network.setOnline(true);
    await tester.pumpAndSettle();
    expect(find.text('Offline'), findsNothing);
    expect(sync.calls, [1]);
  });

  testWidgets('WT01 empty day', (tester) async {
    await open(tester);
    expect(find.text('No visits yet'), findsOneWidget);
    expect(find.byTooltip('Retry All'), findsOneWidget);
  });

  testWidgets('WT02 navigates by route name', (tester) async {
    await form(tester);
    final context = tester.element(find.byType(LogVisitScreen));
    expect(ModalRoute.of(context)?.settings.name, AppRoutes.logVisit);
  });

  testWidgets('WT03 required fields show validation', (tester) async {
    await form(tester);
    await tester.enterText(find.byType(TextFormField).first, '  ');
    await tester.tap(find.text('Save Visit'));
    await tester.pumpAndSettle();
    expect(find.text('Enter shop name'), findsOneWidget);
    expect(find.text('Enter visit outcome'), findsOneWidget);
    expect(dao.rows, isEmpty);
  });

  testWidgets('WT04 save returns to list while sync is still waiting', (
    tester,
  ) async {
    final gate = Completer<bool>();
    sync = TestSync(onSend: (_) => gate.future);
    await fill(tester);
    await tester.enterText(find.byType(TextFormField).last, 'Two boxes');
    await tester.tap(find.text('Save Visit'));
    await tester.pumpAndSettle();
    expect(find.text("Today's Visits"), findsOneWidget);
    expect(find.text('Visit saved on this phone.'), findsOneWidget);
    expect(find.text('Corner Store'), findsOneWidget);
    expect(find.text('Two boxes'), findsOneWidget);
    expect(find.text('Syncing'), findsOneWidget);
    gate.complete(true);
    await tester.pumpAndSettle();
  });

  testWidgets(
    'WT05 status badges distinguish queued, syncing, failed and synced',
    (tester) async {
      final gate = Completer<bool>();
      sync = TestSync(
        onSend: (visit) async => visit.id == 1 ? gate.future : true,
      );
      await seed('A');
      await seed('B', minutesAgo: 10);
      await open(tester);
      expect(find.byIcon(Icons.sync_rounded), findsNWidgets(2));
      expect(find.byIcon(Icons.schedule_rounded), findsOneWidget);
      gate.complete(false);
      await tester.pumpAndSettle();
      expect(find.text('Sync failed'), findsOneWidget);
      expect(find.byIcon(Icons.cloud_off_outlined), findsOneWidget);
      expect(find.byIcon(Icons.cloud_done_outlined), findsOneWidget);
    },
  );

  testWidgets('WT06 retry selected visit', (tester) async {
    await seed('Market');
    await open(tester);
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(sync.calls, [1, 1]);
    expect(find.byIcon(Icons.cloud_done_outlined), findsOneWidget);
    expect(find.text('Retry'), findsNothing);
  });

  testWidgets('WT07 double save inserts once', (tester) async {
    final gate = dao.insertGate = Completer<void>();
    await fill(tester);
    await tester.tap(find.text('Save Visit'));
    await tester.tap(find.text('Save Visit'));
    await tester.pump();
    expect(
      tester
          .widget<FilledButton>(find.widgetWithText(FilledButton, 'Save Visit'))
          .onPressed,
      isNull,
    );
    gate.complete();
    await tester.pumpAndSettle();
    expect(dao.rows, hasLength(1));
  });

  testWidgets('WT08 local error leaves form populated', (tester) async {
    dao.failInsert = true;
    await fill(tester);
    await tester.tap(find.text('Save Visit'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Could not save'), findsOneWidget);
    expect(find.text('Corner Store'), findsOneWidget);
    expect(find.text('Order placed'), findsOneWidget);
    expect(sync.calls, isEmpty);
  });

  testWidgets('WT09 newest first and retry all outstanding visits', (
    tester,
  ) async {
    await seed('Older', minutesAgo: 10);
    await seed('Newer');
    await open(tester);
    expect(
      tester.getTopLeft(find.text('Newer')).dy,
      lessThan(tester.getTopLeft(find.text('Older')).dy),
    );
    await tester.tap(find.byTooltip('Retry All'));
    await tester.pumpAndSettle();
    expect(sync.calls, [1, 2, 1, 2]);
    expect(find.byIcon(Icons.cloud_done_outlined), findsNWidgets(2));
  });

  testWidgets('load error and pull to refresh recover the list', (
    tester,
  ) async {
    dao.failLoad = true;
    await open(tester);
    expect(find.textContaining('Could not load'), findsOneWidget);
    dao.failLoad = false;
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(find.text('No visits yet'), findsOneWidget);
    await seed('Added');
    await tester.drag(find.byType(CustomScrollView), const Offset(0, 400));
    await tester.pumpAndSettle();
    expect(find.text('Added'), findsOneWidget);
  });
}
