import 'dart:io';

// ignore: depend_on_referenced_packages
import 'package:path/path.dart';
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';

import 'migration.dart';

class SqfliteDatabase {
  static final SqfliteDatabase instance = SqfliteDatabase._init();

  SqfliteDatabase._init();

  static Database? _database;

  final String _databaseName = 'financial.db';
  final int _version = 3;


  Future<Database> get database async {
    if (_database != null) return _database!;

    _database = await _getDatabase();

    return _database!;
  }

  Future<Database> _getDatabase() async {
    final directory = await getApplicationDocumentsDirectory();

    final path = join(directory.path, _databaseName);

    return openDatabase(
      path,
      version: _version,
      onConfigure: (db) async {
        await db.execute('PRAGMA foreign_keys = ON');
      },
      onCreate: _createDb,
      onUpgrade: _onUpgrade,
    );
  }

Future<void> _createDb(DatabaseExecutor db, int version) async {
  final batch = db.batch();

  for (final table in Migration.tables) {
    batch.execute(table);
  }

  for (final index in Migration.indexes) {
    batch.execute(index);
  }

  await batch.commit(noResult: true);
}

 Future<void> _onUpgrade(
  Database db,
  int oldVersion,
  int newVersion,
) async {
  if (oldVersion < 3) {
    await db.execute(Migration.syncCursors);
  }
}

  Future<void> _dropTables(DatabaseExecutor db) async {
    await db.execute('DROP TABLE IF EXISTS stock_movements');
    await db.execute('DROP TABLE IF EXISTS transactions');
    await db.execute('DROP TABLE IF EXISTS products');
    await db.execute('DROP TABLE IF EXISTS transaction_categories');
    await db.execute('DROP TABLE IF EXISTS users');
    await db.execute('DROP TABLE IF EXISTS sync_cursors');
  }

  Future<void> close() async {
    if (_database == null) return;

    await _database!.close();

    _database = null;
  }

  Future<void> resetDatabase() async {
    final db = await database;

    await db.transaction((txn) async {
      await _dropTables(txn);
      await _createDb(txn, _version);
    });
  }
}
