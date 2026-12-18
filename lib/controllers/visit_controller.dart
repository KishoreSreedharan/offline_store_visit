import 'dart:async';

import 'package:flutter/foundation.dart';

import '../database/visit_dao.dart';
import '../models/visit_model.dart';
import '../services/sync_service.dart';
import '../services/network_status.dart';
import '../utils/date_utils.dart';

class VisitController extends ChangeNotifier {
  VisitController(
    this._dao,
    this._sync, {
    DateTime Function()? now,
    this._network = const AndroidNetworkStatus(),
  }) : _now = now ?? DateTime.now;

  final NetworkStatus _network;
  StreamSubscription<bool>? _subscription;
  bool? _online;
  bool get offline => _online == false;
  int _disconnects = 0;

  void _setOnline(bool online) {
    if (_disposed || _online == online) return;
    _online = online;
    if (!online) {
      _disconnects++;
      _queue.clear();
      _syncingId = null;
    }
    _notify();
  }

  void _networkChanged(bool online) {
    final reconnected = offline && online;
    _setOnline(online);
    if (reconnected && _active) unawaited(retryAll());
  }

  Future<bool> _canSync() async {
    if (!_active) return false;
    try {
      _setOnline(await _network.online());
    } catch (_) {
      _setOnline(false);
    }
    return _active && _online == true;
  }

  final VisitDao _dao;
  final SyncService _sync;
  final DateTime Function() _now;
  Timer? _retryTimer;
  Timer? _midnightTimer;
  bool _disposed = false;
  bool _active = true;
  int _loadVersion = 0;
  final _queue = <int>{};
  Future<void>? _worker;
  int? _syncingId;

  List<Visit> _visits = const [];
  List<Visit> get visits => _visits;
  DateTime get today => localMidnight(_now());
  bool get isSyncing => _worker != null;
  bool syncing(int id) => !offline && id == _syncingId;
  bool loading = true;
  bool saving = false;
  String? loadError;
  String? syncError;

  Future<void> resume() async {
    _active = true;
    _subscription ??= _network.changes.listen(
      _networkChanged,
      onError: (_) => _setOnline(false),
    );
    _retryTimer?.cancel();
    _retryTimer = Timer.periodic(
      const Duration(seconds: 30),
      (_) => retryAll(),
    );
    _scheduleMidnight();
    await refresh();
    await retryAll();
  }

  void _scheduleMidnight() {
    _midnightTimer?.cancel();
    final now = _now();
    final tomorrow = localMidnight(now, daysAhead: 1);
    _midnightTimer = Timer(tomorrow.difference(now), () {
      unawaited(refresh());
      _scheduleMidnight();
    });
  }

  void pause() {
    _active = false;
    _retryTimer?.cancel();
    _midnightTimer?.cancel();
    _queue.clear();
  }

  Future<void> refresh() async {
    if (_disposed) return;
    final version = ++_loadVersion;
    try {
      final rows = await _dao.forDay(today);
      if (version != _loadVersion || _disposed) return;
      _visits = List.unmodifiable(rows);
      loadError = null;
    } catch (_) {
      if (version != _loadVersion || _disposed) return;
      loadError = 'Could not load visits from this phone.';
    }
    loading = false;
    _notify();
  }

  Future<bool> save(
    String shopName,
    String outcome,
    String note, {
    String? photoPath,
  }) async {
    if (saving || shopName.trim().isEmpty || outcome.trim().isEmpty) {
      return false;
    }
    saving = true;
    _notify();
    final int id;
    try {
      id = await _dao.insert(
        Visit(
          shopName: shopName.trim(),
          outcome: outcome.trim(),
          note: note.trim().isEmpty ? null : note.trim(),
          photoPath: photoPath,
          createdAt: _now().toUtc(),
        ),
      );
    } catch (_) {
      return false;
    } finally {
      saving = false;
      _notify();
    }
    // A failed refresh or upload must never make a committed save look lost.
    unawaited(refresh());
    unawaited(retry(id));
    return true;
  }

  Future<void> retryAll() async {
    if (!await _canSync()) return;
    try {
      final ids = await _dao.outstandingIds();
      if (!_active) return;
      syncError = null;
      if (ids.isEmpty) {
        _notify();
        return;
      }
      await _enqueue(ids);
    } catch (_) {
      syncError = 'Could not check visits for sync.';
      _notify();
    }
  }

  Future<void> retry(int id) => _enqueue([id]);

  Future<void> _enqueue(Iterable<int> ids) {
    if (!_active) return Future.value();
    _queue.addAll(ids.where((id) => id != _syncingId));
    return _worker ??= _drain();
  }

  Future<void> _drain() async {
    // Start after _worker is assigned so listeners can see the busy state.
    await Future<void>.value();
    syncError = null;
    while (_active && _queue.isNotEmpty) {
      final id = _queue.first;
      _queue.remove(id);
      _syncingId = id;
      try {
        final visit = await _dao.outstandingVisit(id);
        if (visit == null || !await _canSync()) continue;
        final generation = _disconnects;
        _notify();
        bool acknowledged;
        try {
          acknowledged = await _sync.syncVisit(visit);
        } catch (_) {
          acknowledged = false;
        }
        // Never accept a simulated acknowledgment across a dropped connection.
        if (!await _canSync() || generation != _disconnects) continue;
        if (acknowledged) {
          await _dao.recordSuccess(id, _now().toUtc());
        } else {
          await _dao.recordFailure(id);
        }
        await refresh();
      } catch (_) {
        syncError = 'Could not update sync status. Your visits are saved.';
      } finally {
        _syncingId = null;
      }
    }
    _worker = null;
    _notify();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    unawaited(_subscription?.cancel());
    pause();
    super.dispose();
  }
}
