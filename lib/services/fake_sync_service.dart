import '../models/visit_model.dart';
import 'sync_service.dart';

/// The controller checks connectivity before sending and accepting a result.
class FakeSyncService implements SyncService {
  const FakeSyncService({this.delay = const Duration(seconds: 1)});
  final Duration delay;

  @override
  Future<bool> syncVisit(Visit visit) async {
    if (visit.id == null) throw StateError('Save before syncing');
    await Future<void>.delayed(delay);
    return true;
  }
}
