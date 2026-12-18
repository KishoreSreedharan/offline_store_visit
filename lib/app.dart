import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'controllers/visit_controller.dart';
import 'routes/app_routes.dart';
import 'services/shop_photo.dart';
import 'views/log_visit_screen.dart';
import 'views/today_visits_screen.dart';

class VisitApp extends StatefulWidget {
  const VisitApp({super.key, this.recoveredPhoto, this.photos});
  final File? recoveredPhoto;
  final ShopPhoto? photos;

  @override
  State<VisitApp> createState() => _VisitAppState();
}

class _VisitAppState extends State<VisitApp> {
  late final AppLifecycleListener _listener;
  late File? _recovered = widget.recoveredPhoto;

  File? takeRecoveredPhoto() {
    final photo = _recovered;
    _recovered = null;
    return photo;
  }

  @override
  void initState() {
    super.initState();
    final controller = context.read<VisitController>();
    _listener = AppLifecycleListener(
      onStateChange: (state) {
        if (state == AppLifecycleState.resumed) {
          unawaited(controller.resume());
        } else {
          controller.pause();
        }
      },
    );
    unawaited(controller.resume());
  }

  @override
  void dispose() {
    _listener.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const primary = Color(0xff006953);
    const canvas = Color(0xfff4f7f6);
    final colors = ColorScheme.fromSeed(seedColor: primary).copyWith(
      primary: primary,
      surface: Colors.white,
      onSurface: const Color(0xff142e2a),
      onSurfaceVariant: const Color(0xff516662),
      outlineVariant: const Color(0xffdae4e0),
    );
    return MaterialApp(
      title: 'Field Visits',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: colors,
        scaffoldBackgroundColor: canvas,
        appBarTheme: const AppBarTheme(
          backgroundColor: canvas,
          surfaceTintColor: Colors.transparent,
          centerTitle: false,
          titleTextStyle: TextStyle(
            color: Color(0xff142e2a),
            fontSize: 22,
            fontWeight: FontWeight.w700,
          ),
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: Colors.white,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: Color(0xffb8cac4)),
          ),
        ),
        floatingActionButtonTheme: const FloatingActionButtonThemeData(
          backgroundColor: primary,
          foregroundColor: Colors.white,
          elevation: 3,
        ),
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
            minimumSize: const Size.fromHeight(54),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
            textStyle: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ),
      initialRoute: widget.recoveredPhoto == null
          ? AppRoutes.today
          : AppRoutes.logVisit,
      routes: {
        AppRoutes.today: (_) => const TodayVisitsScreen(),
        AppRoutes.logVisit: (_) => LogVisitScreen(
          photos: widget.photos ?? ShopPhoto(),
          initialPhoto: takeRecoveredPhoto(),
        ),
      },
    );
  }
}
