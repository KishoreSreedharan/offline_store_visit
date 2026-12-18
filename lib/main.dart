import 'dart:io';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'app.dart';
import 'controllers/visit_controller.dart';
import 'database/database_helper.dart';
import 'database/visit_dao.dart';
import 'services/fake_sync_service.dart';
import 'services/shop_photo.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  File? recovered;
  try {
    recovered = await ShopPhoto().recover();
  } catch (error) {
    debugPrint('Photo recovery failed: $error');
  }
  runApp(
    ChangeNotifierProvider(
      create: (_) =>
          VisitController(VisitDao(DatabaseHelper()), const FakeSyncService()),
      child: VisitApp(recoveredPhoto: recovered),
    ),
  );
}
