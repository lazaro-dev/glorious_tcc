import 'package:glorious_tcc/core/enums/sync_status.dart';
import 'package:glorious_tcc/core/enums/transaction_type.dart';
import 'package:glorious_tcc/data/database/sqflite_database.dart';
import 'package:glorious_tcc/features/categories/entities/category.dart';

import 'category_repository.dart';

class CategoryRepositoryImpl implements CategoryRepository {
  final SqfliteDatabase _database;

  CategoryRepositoryImpl({
    SqfliteDatabase? database,
  }) : _database = database ?? SqfliteDatabase.instance;

  @override
  Future<void> create(Category category) async {
    final db = await _database.database;

    await db.insert(
      'transaction_categories',
      _toMap(category),
    );
  }

  @override
  Future<void> update(Category category) async {
    final db = await _database.database;

    await db.update(
      'transaction_categories',
      {
        'name': category.name,
        'type': category.type.name,
        'updatedAt': _dateToString(category.updatedAt),
        'deletedAt': category.deletedAt == null
            ? null
            : _dateToString(category.deletedAt!),
        'syncStatus': SyncStatus.pending.name,
        'synchronizedAt': null,
        'syncMessage': null,
      },
      where: 'uuid = ? AND userUuid = ?',
      whereArgs: [category.uuid, category.userUuid],
    );
  }

  @override
  Future<void> softDelete({
    required String uuid,
    required String userUuid,
    required DateTime deletedAt,
  }) async {
    final db = await _database.database;

    await db.update(
      'transaction_categories',
      {
        'deletedAt': _dateToString(deletedAt),
        'updatedAt': _dateToString(deletedAt),
        'syncStatus': SyncStatus.pending.name,
        'synchronizedAt': null,
        'syncMessage': null,
      },
      where: 'uuid = ? AND userUuid = ?',
      whereArgs: [uuid, userUuid],
    );
  }

  @override
  Future<Category?> findByUuid({
    required String uuid,
    required String userUuid,
  }) async {
    final db = await _database.database;

    final result = await db.query(
      'transaction_categories',
      where: 'uuid = ? AND userUuid = ?',
      whereArgs: [uuid, userUuid],
      limit: 1,
    );

    if (result.isEmpty) return null;

    return _fromMap(result.first);
  }

  @override
  Future<List<Category>> findAll({
    required String userUuid,
    TransactionType? type,
    bool includeDeleted = false,
  }) async {
    final db = await _database.database;

    final conditions = <String>['userUuid = ?'];
    final arguments = <Object?>[userUuid];

    if (type != null) {
      conditions.add('type = ?');
      arguments.add(type.name);
    }

    if (!includeDeleted) {
      conditions.add('deletedAt IS NULL');
    }

    final result = await db.query(
      'transaction_categories',
      where: conditions.join(' AND '),
      whereArgs: arguments,
      orderBy: 'name ASC',
    );

    return result.map(_fromMap).toList();
  }

  @override
  Future<List<Category>> findPending(String userUuid) async {
    final db = await _database.database;

    final result = await db.query(
      'transaction_categories',
      where: 'userUuid = ? AND syncStatus IN (?, ?)',
      whereArgs: [
        userUuid,
        SyncStatus.pending.name,
        SyncStatus.rejected.name,
      ],
      orderBy: 'createdAt ASC',
    );

    // Inclui registros excluídos logicamente.
    // Eles também precisam ser enviados ao servidor.
    return result.map(_fromMap).toList();
  }

  @override
  Future<void> markAsSynced({
    required String uuid,
    required String userUuid,
    required DateTime expectedUpdatedAt,
    required DateTime synchronizedAt,
  }) async {
    final db = await _database.database;

    await db.update(
      'transaction_categories',
      {
        'syncStatus': SyncStatus.synced.name,
        'synchronizedAt': _dateToString(synchronizedAt),
        'syncMessage': null,
      },
      where: 'uuid = ? AND userUuid = ? AND updatedAt = ?',
      whereArgs: [
        uuid,
        userUuid,
        _dateToString(expectedUpdatedAt),
      ],
    );
  }

  @override
  Future<void> markAsRejected({
    required String uuid,
    required String userUuid,
    required DateTime expectedUpdatedAt,
    required String? message,
  }) async {
    final db = await _database.database;

    await db.update(
      'transaction_categories',
      {
        'syncStatus': SyncStatus.rejected.name,
        'synchronizedAt': null,
        'syncMessage': message,
      },
      where: 'uuid = ? AND userUuid = ? AND updatedAt = ?',
      whereArgs: [
        uuid,
        userUuid,
        _dateToString(expectedUpdatedAt),
      ],
    );
  }

  @override
  Future<void> upsertFromRemote(
    Category category, {
    DateTime? replacingLocalUpdatedAt,
  }) async {
    final db = await _database.database;

    await db.transaction((txn) async {
      final existing = await txn.query(
        'transaction_categories',
        columns: ['userUuid', 'syncStatus', 'updatedAt'],
        where: 'uuid = ?',
        whereArgs: [category.uuid],
        limit: 1,
      );

      if (existing.isNotEmpty &&
          existing.first['userUuid'] != category.userUuid) {
        throw StateError(
          'A categoria pertence a outro usuário.',
        );
      }

      // Não sobrescreve alterações locais ainda não sincronizadas.
      if (existing.isNotEmpty &&
          existing.first['syncStatus'] == SyncStatus.pending.name &&
          (replacingLocalUpdatedAt == null ||
              existing.first['updatedAt'] !=
                  _dateToString(replacingLocalUpdatedAt))) {
        return;
      }

      final data = _toMap(category);

      data['syncStatus'] = SyncStatus.synced.name;
      data['synchronizedAt'] = _dateToString(DateTime.now());
      data['syncMessage'] = null;

      if (existing.isEmpty) {
        await txn.insert('transaction_categories', data);
      } else {
        data.remove('uuid');

        await txn.update(
          'transaction_categories',
          data,
          where: 'uuid = ? AND userUuid = ?',
          whereArgs: [category.uuid, category.userUuid],
        );
      }
    });
  }

  Map<String, dynamic> _toMap(Category category) {
    return {
      'uuid': category.uuid,
      'name': category.name,
      'type': category.type.name,
      'userUuid': category.userUuid,
      'createdAt': _dateToString(category.createdAt),
      'updatedAt': _dateToString(category.updatedAt),
      'deletedAt': category.deletedAt == null
          ? null
          : _dateToString(category.deletedAt!),
      'syncStatus': category.syncStatus.name,
      'synchronizedAt': category.synchronizedAt == null
          ? null
          : _dateToString(category.synchronizedAt!),
      'syncMessage': category.syncMessage,
    };
  }

  Category _fromMap(Map<String, dynamic> map) {
    return Category(
      uuid: map['uuid'] as String,
      name: map['name'] as String,
      type: TransactionType.values.byName(
        map['type'] as String,
      ),
      userUuid: map['userUuid'] as String,
      createdAt: DateTime.parse(map['createdAt'] as String),
      updatedAt: DateTime.parse(map['updatedAt'] as String),
      deletedAt: map['deletedAt'] == null
          ? null
          : DateTime.parse(map['deletedAt'] as String),
      syncStatus: SyncStatus.values.byName(
        map['syncStatus'] as String,
      ),
      synchronizedAt: map['synchronizedAt'] == null
          ? null
          : DateTime.parse(map['synchronizedAt'] as String),
      syncMessage: map['syncMessage'] as String?,
    );
  }

  String _dateToString(DateTime date) {
    return date.toUtc().toIso8601String();
  }
}
