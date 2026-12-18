import '../models/visit_model.dart';

abstract interface class SyncService {
  /// Use visit.id as the request key. Return true only after acknowledgment.
  Future<bool> syncVisit(Visit visit);
}
