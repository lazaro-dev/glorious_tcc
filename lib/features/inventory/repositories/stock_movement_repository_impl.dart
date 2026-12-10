import 'package:glorious_tcc/core/enums/stock_movement_type.dart';
import 'package:glorious_tcc/core/enums/sync_status.dart';
import 'package:glorious_tcc/data/database/sqflite_database.dart';
import 'package:glorious_tcc/features/inventory/entities/stock_movement.dart';
import 'package:sqflite/sqflite.dart';

import 'stock_movement_repository.dart';

class StockMovementRepositoryImpl implements StockMovementRepository {
  final SqfliteDatabase _database;

  StockMovementRepositoryImpl({
    SqfliteDatabase? database,
  }) : _database = database ?? SqfliteDatabase.instance;

  @override
  Future<void> create(StockMovement movement) async {
    final db = await _database.database;

    await db.insert(
      'stock_movements',
      _toMap(movement),
    );
  }

  @override
  Future<void> update(StockMovement movement) async {
    final db = await _database.database;

    await db.update(
      'stock_movements',
      {
        'productUuid': movement.productUuid,
        'type': movement.type.name,
        'quantity': movement.quantity,
        'description': movement.description,
        'date': _dateToString(movement.date),
        'updatedAt': _dateToString(movement.updatedAt),
        'deletedAt': movement.deletedAt == null
            ? null
            : _dateToString(movement.deletedAt!),
        'syncStatus': SyncStatus.pending.name,
        'synchronizedAt': null,
        'syncMessage': null,
      },
      where: 'uuid = ? AND userUuid = ?',
      whereArgs: [
        movement.uuid,
        movement.userUuid,
      ],
    );
  }

  @override
  Future<StockMovement?> findByUuid({
    required String uuid,
    required String userUuid,
  }) async {
    final db = await _database.database;

    final result = await db.query(
      'stock_movements',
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
      'stock_movements',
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
      'stock_movements',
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
      'stock_movements',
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
  Future<double> calculateBalance({
    required String productUuid,
    required String userUuid,
  }) async {
    final db = await _database.database;

    final result = await db.rawQuery(
      '''
    SELECT COALESCE(
      SUM(
        CASE
          WHEN type = 'entry' THEN quantity
          WHEN type = 'exit' THEN -quantity
          ELSE 0
        END
      ),
      0
    ) AS balance
    FROM stock_movements
    WHERE productUuid = ?
      AND userUuid = ?
      AND deletedAt IS NULL
      AND syncStatus != 'rejected'
    ''',
      [productUuid, userUuid],
    );

    return (result.first['balance'] as num).toDouble();
  }

  @override
  Future<List<StockMovement>> findAll({
    required String userUuid,
    String? productUuid,
    DateTime? startDate,
    DateTime? endDate,
    bool includeDeleted = false,
  }) async {
    final db = await _database.database;

    final conditions = <String>['userUuid = ?'];
    final arguments = <Object?>[userUuid];

    if (productUuid != null) {
      conditions.add('productUuid = ?');
      arguments.add(productUuid);
    }

    if (startDate != null) {
      conditions.add('date >= ?');
      arguments.add(_dateToString(startDate));
    }

    if (endDate != null) {
      conditions.add('date <= ?');
      arguments.add(_dateToString(endDate));
    }

    if (!includeDeleted) {
      conditions.add('deletedAt IS NULL');
    }

    final result = await db.query(
      'stock_movements',
      where: conditions.join(' AND '),
      whereArgs: arguments,
      orderBy: 'date DESC',
    );

    return result.map(_fromMap).toList();
  }

  @override
  Future<List<StockMovement>> findPending(String userUuid) async {
    final db = await _database.database;

    final result = await db.query(
      'stock_movements',
      where: 'userUuid = ? AND syncStatus IN (?, ?)',
      whereArgs: [
        userUuid,
        SyncStatus.pending.name,
        SyncStatus.rejected.name,
      ],
      orderBy: 'createdAt ASC',
    );

    return result.map(_fromMap).toList();
  }

  @override
  Future<void> upsertFromRemote(
    StockMovement movement, {
    DateTime? replacingLocalUpdatedAt,
  }) async {
    final db = await _database.database;

    await db.transaction((txn) async {
      final existing = await txn.query(
        'stock_movements',
        columns: ['userUuid', 'syncStatus', 'updatedAt'],
        where: 'uuid = ?',
        whereArgs: [movement.uuid],
        limit: 1,
      );

      if (existing.isNotEmpty &&
          existing.first['userUuid'] != movement.userUuid) {
        throw StateError(
          'A movimentação de estoque pertence a outro usuário.',
        );
      }

      if (existing.isNotEmpty &&
          existing.first['syncStatus'] == SyncStatus.pending.name &&
          (replacingLocalUpdatedAt == null ||
              existing.first['updatedAt'] !=
                  _dateToString(replacingLocalUpdatedAt))) {
        return;
      }

      final data = _toMap(movement);

      data['syncStatus'] = SyncStatus.synced.name;
      data['synchronizedAt'] = _dateToString(DateTime.now());
      data['syncMessage'] = null;

      if (existing.isEmpty) {
        await txn.insert('stock_movements', data);
      } else {
        data.remove('uuid');

        await txn.update(
          'stock_movements',
          data,
          where: 'uuid = ? AND userUuid = ?',
          whereArgs: [
            movement.uuid,
            movement.userUuid,
          ],
        );
      }
    });
  }

  @override
  Future<void> saveWithBalanceValidation(
    StockMovement movement,
  ) async {
    final db = await _database.database;

    await db.transaction((txn) async {
      final existingResult = await txn.query(
        'stock_movements',
        where: 'uuid = ? AND userUuid = ?',
        whereArgs: [movement.uuid, movement.userUuid],
        limit: 1,
      );

      StockMovement? existing;

      if (existingResult.isNotEmpty) {
        existing = _fromMap(existingResult.first);

        if (existing.isDeleted) {
          throw StateError(
            'Não é possível alterar uma movimentação excluída.',
          );
        }
      }

      // Se a movimentação estiver sendo transferida para outro produto,
      // precisamos validar também o saldo do produto anterior.
      if (existing != null && existing.productUuid != movement.productUuid) {
        final oldBalance = await _calculateBalanceInTransaction(
          txn,
          productUuid: existing.productUuid,
          userUuid: movement.userUuid,
          excludingUuid: existing.uuid,
        );

        if (oldBalance < 0) {
          throw StateError(
            'A alteração deixaria o estoque do produto anterior negativo.',
          );
        }
      }

      // Calcula o saldo desconsiderando a movimentação anterior,
      // caso seja uma atualização.
      final currentBalance = await _calculateBalanceInTransaction(
        txn,
        productUuid: movement.productUuid,
        userUuid: movement.userUuid,
        excludingUuid: existing?.uuid,
      );

      final newBalance = currentBalance +
          (movement.type == StockMovementType.entry
              ? movement.quantity
              : -movement.quantity);

      if (newBalance < 0) {
        throw StateError(
          'Estoque insuficiente para realizar esta operação.',
        );
      }

      final data = _toMap(movement);

      if (existing == null) {
        await txn.insert(
          'stock_movements',
          data,
        );
      } else {
        data.remove('uuid');

        final affectedRows = await txn.update(
          'stock_movements',
          data,
          where: 'uuid = ? AND userUuid = ?',
          whereArgs: [
            movement.uuid,
            movement.userUuid,
          ],
        );

        if (affectedRows == 0) {
          throw StateError(
            'Não foi possível atualizar a movimentação.',
          );
        }
      }
    });
  }

  @override
  Future<void> softDeleteWithBalanceValidation({
    required String uuid,
    required String userUuid,
    required DateTime deletedAt,
  }) async {
    final db = await _database.database;

    await db.transaction((txn) async {
      final result = await txn.query(
        'stock_movements',
        where: 'uuid = ? AND userUuid = ?',
        whereArgs: [uuid, userUuid],
        limit: 1,
      );

      if (result.isEmpty) {
        throw StateError('Movimentação não encontrada.');
      }

      final movement = _fromMap(result.first);

      if (movement.isDeleted) {
        throw StateError('Movimentação já foi excluída.');
      }

      // Calcula o saldo sem considerar a movimentação que será excluída.
      final resultingBalance = await _calculateBalanceInTransaction(
        txn,
        productUuid: movement.productUuid,
        userUuid: userUuid,
        excludingUuid: movement.uuid,
      );

      if (resultingBalance < 0) {
        throw StateError(
          'Não é possível excluir esta movimentação, '
          'pois o saldo do produto ficaria negativo.',
        );
      }

      final affectedRows = await txn.update(
        'stock_movements',
        {
          'deletedAt': _dateToString(deletedAt),
          'updatedAt': _dateToString(deletedAt),
          'syncStatus': SyncStatus.pending.name,
          'synchronizedAt': null,
        },
        where: 'uuid = ? AND userUuid = ?',
        whereArgs: [uuid, userUuid],
      );

      if (affectedRows == 0) {
        throw StateError(
          'Não foi possível excluir a movimentação.',
        );
      }
    });
  }

  Future<double> _calculateBalanceInTransaction(
    DatabaseExecutor txn, {
    required String productUuid,
    required String userUuid,
    String? excludingUuid,
  }) async {
    final result = await txn.rawQuery(
      '''
    SELECT COALESCE(
      SUM(
        CASE
          WHEN type = 'entry' THEN quantity
          WHEN type = 'exit' THEN -quantity
          ELSE 0
        END
      ),
      0
    ) AS balance
    FROM stock_movements
    WHERE productUuid = ?
      AND userUuid = ?
      AND deletedAt IS NULL
      AND syncStatus != 'rejected'
      ${excludingUuid != null ? 'AND uuid != ?' : ''}
    ''',
      [
        productUuid,
        userUuid,
        if (excludingUuid != null) excludingUuid,
      ],
    );

    return (result.first['balance'] as num).toDouble();
  }

  Map<String, dynamic> _toMap(StockMovement movement) {
    return {
      'uuid': movement.uuid,
      'productUuid': movement.productUuid,
      'type': movement.type.name,
      'quantity': movement.quantity,
      'description': movement.description,
      'date': _dateToString(movement.date),
      'userUuid': movement.userUuid,
      'createdAt': _dateToString(movement.createdAt),
      'updatedAt': _dateToString(movement.updatedAt),
      'deletedAt': movement.deletedAt == null
          ? null
          : _dateToString(movement.deletedAt!),
      'syncStatus': movement.syncStatus.name,
      'synchronizedAt': movement.synchronizedAt == null
          ? null
          : _dateToString(movement.synchronizedAt!),
      'syncMessage': movement.syncMessage,
    };
  }

  StockMovement _fromMap(Map<String, dynamic> map) {
    return StockMovement(
      uuid: map['uuid'] as String,
      productUuid: map['productUuid'] as String,
      type: StockMovementType.values.byName(
        map['type'] as String,
      ),
      quantity: (map['quantity'] as num).toDouble(),
      description: map['description'] as String?,
      date: DateTime.parse(map['date'] as String),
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
