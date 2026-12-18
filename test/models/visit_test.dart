import 'package:flutter_test/flutter_test.dart';
import 'package:local_data_sync/models/sync_status.dart';
import 'package:local_data_sync/models/visit_model.dart';
import 'package:local_data_sync/utils/validators.dart';

void main() {
  test('UT01 visit including sync metadata round-trips', () {
    final visit = Visit(
      id: 5,
      shopName: "Mary's",
      outcome: 'Sold',
      note: 'Two',
      createdAt: DateTime.utc(2025),
      status: SyncStatus.synced,
      retryCount: 2,
      syncedAt: DateTime.utc(2025, 1, 2),
    );
    expect(Visit.fromMap(visit.toMap()).toMap(), visit.toMap());
  });
  test(
    'UT02 empty shop name',
    () => expect(requiredText('', 'shop name'), isNotNull),
  );
  test(
    'UT03 whitespace outcome',
    () => expect(requiredText('   ', 'visit outcome'), isNotNull),
  );
}
