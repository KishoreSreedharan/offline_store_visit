import 'package:flutter_test/flutter_test.dart';
import 'package:local_data_sync/services/fake_sync_service.dart';
import 'package:local_data_sync/models/visit_model.dart';

void main() {
  test('The stub accepts both first attempts and retries', () async {
    final visit = Visit(
      id: 1,
      shopName: 'A',
      outcome: 'Sold',
      createdAt: DateTime.utc(2026),
    );
    const stub = FakeSyncService(delay: Duration.zero);
    expect(await stub.syncVisit(visit), isTrue);
    final retry = Visit.fromMap({
      ...visit.toMap(),
      'retry_count': 1,
      'sync_status': 'failed',
    });
    expect(
      await const FakeSyncService(delay: Duration.zero).syncVisit(retry),
      isTrue,
    );
  });
}
