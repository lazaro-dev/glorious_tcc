import 'package:glorious_tcc/core/enums/sync_status.dart';
import 'package:glorious_tcc/data/database/sqflite_database.dart';
import 'package:glorious_tcc/features/inventory/entities/product.dart';

import 'product_repository.dart';

class ProductRepositoryImpl implements ProductRepository {
  final SqfliteDatabase _database;

  ProductRepositoryImpl({
    SqfliteDatabase? database,
  }) : _database = database ?? SqfliteDatabase.instance;

  @override
  Future<void> create(Product product) async {
    final db = await _database.database;

    await db.insert(
      'products',
      _toMap(product),
    );
  }

  @override
  Future<void> update(Product product) async {
    final db = await _database.database;

    await db.update(
      'products',
      {
        'name': product.name,
        'description': product.description,
        'unit': product.unit,
        'updatedAt': _dateToString(product.updatedAt),
        'deletedAt': product.deletedAt == null
            ? null
            : _dateToString(product.deletedAt!),
        'syncStatus': SyncStatus.pending.name,
        'synchronizedAt': null,
        'syncMessage': null,
      },
      where: 'uuid = ? AND userUuid = ?',
      whereArgs: [
        product.uuid,
        product.userUuid,
      ],
    );
  }

  @override
  Future<Product?> findByUuid({
    required String uuid,
    required String userUuid,
  }) async {
    final db = await _database.database;

    final result = await db.query(
      'products',
      where: 'uuid = ? AND userUuid = ?',
      whereArgs: [uuid, userUuid],
      limit: 1,
    );

    if (result.isEmpty) return null;

    return _fromMap(result.first);
  }

  @override
  Future<void> softDelete({
    required String uuid,
    required String userUuid,
    required DateTime deletedAt,
  }) async {
    final db = await _database.database;

    await db.update(
      'products',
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
  Future<void> markAsSynced({
    required String uuid,
    required String userUuid,
    required DateTime expectedUpdatedAt,
    required DateTime synchronizedAt,
  }) async {
    final db = await _database.database;

    await db.update(
      'products',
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
      'products',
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
  Future<List<Product>> findAll({
    required String userUuid,
    bool includeDeleted = false,
  }) async {
    final db = await _database.database;

    final conditions = <String>['userUuid = ?'];
    final arguments = <Object?>[userUuid];

    if (!includeDeleted) {
      conditions.add('deletedAt IS NULL');
    }

    final result = await db.query(
      'products',
      where: conditions.join(' AND '),
      whereArgs: arguments,
      orderBy: 'name ASC',
    );

    return result.map(_fromMap).toList();
  }

  @override
  Future<List<Product>> findPending(String userUuid) async {
    final db = await _database.database;

    final result = await db.query(
      'products',
      where: 'userUuid = ? AND syncStatus IN (?, ?)',
      whereArgs: [
        userUuid,
        SyncStatus.pending.name,
        SyncStatus.rejected.name,
      ],
      orderBy: 'createdAt ASC',
    );

    // Inclui produtos excluídos logicamente.
    return result.map(_fromMap).toList();
  }

  @override
  Future<void> upsertFromRemote(
    Product product, {
    DateTime? replacingLocalUpdatedAt,
  }) async {
    final db = await _database.database;

    await db.transaction((txn) async {
      final existing = await txn.query(
        'products',
        columns: ['userUuid', 'syncStatus', 'updatedAt'],
        where: 'uuid = ?',
        whereArgs: [product.uuid],
        limit: 1,
      );

      if (existing.isNotEmpty &&
          existing.first['userUuid'] != product.userUuid) {
        throw StateError(
          'O produto pertence a outro usuário.',
        );
      }

      if (existing.isNotEmpty &&
          existing.first['syncStatus'] == SyncStatus.pending.name &&
          (replacingLocalUpdatedAt == null ||
              existing.first['updatedAt'] !=
                  _dateToString(replacingLocalUpdatedAt))) {
        return;
      }

      final data = _toMap(product);

      data['syncStatus'] = SyncStatus.synced.name;
      data['synchronizedAt'] = _dateToString(DateTime.now());
      data['syncMessage'] = null;

      if (existing.isEmpty) {
        await txn.insert('products', data);
      } else {
        data.remove('uuid');

        await txn.update(
          'products',
          data,
          where: 'uuid = ? AND userUuid = ?',
          whereArgs: [
            product.uuid,
            product.userUuid,
          ],
        );
      }
    });
  }

  Map<String, dynamic> _toMap(Product product) {
    return {
      'uuid': product.uuid,
      'name': product.name,
      'description': product.description,
      'unit': product.unit,
      'userUuid': product.userUuid,
      'createdAt': _dateToString(product.createdAt),
      'updatedAt': _dateToString(product.updatedAt),
      'deletedAt':
          product.deletedAt == null ? null : _dateToString(product.deletedAt!),
      'syncStatus': product.syncStatus.name,
      'synchronizedAt': product.synchronizedAt == null
          ? null
          : _dateToString(product.synchronizedAt!),
      'syncMessage': product.syncMessage,
    };
  }

  Product _fromMap(Map<String, dynamic> map) {
    return Product(
      uuid: map['uuid'] as String,
      name: map['name'] as String,
      description: map['description'] as String?,
      unit: map['unit'] as String,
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
