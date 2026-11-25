import 'package:glorious_tcc/core/sync/storage/sync_cursor_storage.dart';
import 'package:glorious_tcc/data/database/sqflite_database.dart';
import 'package:sqflite/sqflite.dart';

class SyncCursorStorageImpl implements SyncCursorStorage {
  final SqfliteDatabase _database;

  SyncCursorStorageImpl({
    required SqfliteDatabase database,
  }) : _database = database;

  @override
  Future<String?> read(String userUuid) async {
    final db = await _database.database;

    final result = await db.query(
      'sync_cursors',
      columns: ['cursor'],
      where: 'userUuid = ?',
      whereArgs: [userUuid],
      limit: 1,
    );

    if (result.isEmpty) return null;

    return result.first['cursor'] as String?;
  }

  @override
  Future<void> save({
    required String userUuid,
    required String cursor,
  }) async {
    final db = await _database.database;

    await db.insert(
      'sync_cursors',
      {
        'userUuid': userUuid,
        'cursor': cursor,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  @override
  Future<void> delete(String userUuid) async {
    final db = await _database.database;

    await db.delete(
      'sync_cursors',
      where: 'userUuid = ?',
      whereArgs: [userUuid],
    );
  }
}