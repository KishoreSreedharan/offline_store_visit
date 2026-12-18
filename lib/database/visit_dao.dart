import 'dart:io';

import '../models/visit_model.dart';
import '../utils/date_utils.dart';
import 'database_helper.dart';

class VisitDao {
  VisitDao(this._helper);
  final DatabaseHelper _helper;

  Future<int> insert(Visit visit) async {
    final db = await _helper.database;
    final row = visit.toMap();
    final source = visit.photoPath;
    if (source == null) return db.insert('visits', row);

    // Only store a durable, app-private copy. Leave the form's preview intact
    // on failure so the agent can retry without taking another picture.
    final folder = await Directory('${db.path}.photos').create(recursive: true);
    final photo = File(
      '${folder.path}/${DateTime.now().microsecondsSinceEpoch}-${File(source).uri.pathSegments.last}',
    );
    await photo.create(exclusive: true);
    try {
      await File(source).copy(photo.path);
      row['photo_path'] = photo.path;
      return await db.insert('visits', row);
    } catch (_) {
      if (await photo.exists()) await photo.delete();
      rethrow;
    }
  }

  Future<List<Visit>> forDay(DateTime day) async {
    final rows = await (await _helper.database).query(
      'visits',
      where: 'created_at >= ? AND created_at < ?',
      whereArgs: [
        localMidnight(day).millisecondsSinceEpoch,
        localMidnight(day, daysAhead: 1).millisecondsSinceEpoch,
      ],
      orderBy: 'created_at DESC, id DESC',
    );
    return rows.map(Visit.fromMap).toList();
  }

  Future<List<int>> outstandingIds() async {
    final rows = await (await _helper.database).query(
      'visits',
      columns: ['id'],
      where: "sync_status != 'synced'",
      orderBy: 'id',
    );
    return rows.map((row) => row['id'] as int).toList();
  }

  Future<Visit?> outstandingVisit(int id) async {
    final rows = await (await _helper.database).query(
      'visits',
      where: "id = ? AND sync_status != 'synced'",
      whereArgs: [id],
    );
    return rows.isEmpty ? null : Visit.fromMap(rows.single);
  }

  Future<void> recordFailure(int id) async {
    await (await _helper.database).rawUpdate(
      "UPDATE visits SET sync_status = 'failed', retry_count = retry_count + 1 "
      "WHERE id = ? AND sync_status != 'synced'",
      [id],
    );
  }

  Future<void> recordSuccess(int id, DateTime time) async {
    await (await _helper.database).update(
      'visits',
      {'sync_status': 'synced', 'synced_at': time.millisecondsSinceEpoch},
      where: 'id = ?',
      whereArgs: [id],
    );
  }
}
