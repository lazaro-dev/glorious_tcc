import 'package:glorious_tcc/core/enums/sync_status.dart';
import 'package:glorious_tcc/core/enums/transaction_type.dart';
import 'package:glorious_tcc/data/database/sqflite_database.dart';
import 'package:glorious_tcc/features/financial/entities/financial_transaction.dart';

import 'financial_transaction_repository.dart';

class FinancialTransactionRepositoryImpl
    implements FinancialTransactionRepository {
  final SqfliteDatabase _database;

  FinancialTransactionRepositoryImpl({
    SqfliteDatabase? database,
  }) : _database = database ?? SqfliteDatabase.instance;

  @override
  Future<void> create(FinancialTransaction transaction) async {
    final db = await _database.database;

    await db.insert(
      'transactions',
      _toMap(transaction),
    );
  }

  @override
  Future<void> update(FinancialTransaction transaction) async {
    final db = await _database.database;

    await db.update(
      'transactions',
      {
        'description': transaction.description,
        'amount': transaction.amount,
        'date': _dateToString(transaction.date),
        'type': transaction.type.name,
        'categoryUuid': transaction.categoryUuid,
        'updatedAt': _dateToString(transaction.updatedAt),
        'deletedAt': transaction.deletedAt == null
            ? null
            : _dateToString(transaction.deletedAt!),
        'syncStatus': SyncStatus.pending.name,
        'synchronizedAt': null,
        'syncMessage': null,
      },
      where: 'uuid = ? AND userUuid = ?',
      whereArgs: [
        transaction.uuid,
        transaction.userUuid,
      ],
    );
  }

  @override
  Future<FinancialTransaction?> findByUuid({
    required String uuid,
    required String userUuid,
  }) async {
    final db = await _database.database;

    final result = await db.query(
      'transactions',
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
      'transactions',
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
      'transactions',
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
      'transactions',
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
  Future<List<FinancialTransaction>> findAll({
    required String userUuid,
    TransactionType? type,
    String? categoryUuid,
    DateTime? startDate,
    DateTime? endDate,
    bool includeDeleted = false,
  }) async {
    final db = await _database.database;

    final conditions = <String>['userUuid = ?'];
    final arguments = <Object?>[userUuid];

    if (type != null) {
      conditions.add('type = ?');
      arguments.add(type.name);
    }

    if (categoryUuid != null) {
      conditions.add('categoryUuid = ?');
      arguments.add(categoryUuid);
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
      'transactions',
      where: conditions.join(' AND '),
      whereArgs: arguments,
      orderBy: 'date DESC',
    );

    return result.map(_fromMap).toList();
  }

  @override
  Future<List<FinancialTransaction>> findPending(
    String userUuid,
  ) async {
    final db = await _database.database;

    final result = await db.query(
      'transactions',
      where: 'userUuid = ? AND syncStatus IN (?, ?)',
      whereArgs: [
        userUuid,
        SyncStatus.pending.name,
        SyncStatus.rejected.name,
      ],
      orderBy: 'createdAt ASC',
    );

    // Inclui registros excluídos logicamente.
    return result.map(_fromMap).toList();
  }

  @override
  Future<void> upsertFromRemote(
    FinancialTransaction transaction, {
    DateTime? replacingLocalUpdatedAt,
  }) async {
    final db = await _database.database;

    await db.transaction((txn) async {
      final existing = await txn.query(
        'transactions',
        columns: ['userUuid', 'syncStatus', 'updatedAt'],
        where: 'uuid = ?',
        whereArgs: [transaction.uuid],
        limit: 1,
      );

      if (existing.isNotEmpty &&
          existing.first['userUuid'] != transaction.userUuid) {
        throw StateError(
          'A movimentação financeira pertence a outro usuário.',
        );
      }

      if (existing.isNotEmpty &&
          existing.first['syncStatus'] == SyncStatus.pending.name &&
          (replacingLocalUpdatedAt == null ||
              existing.first['updatedAt'] !=
                  _dateToString(replacingLocalUpdatedAt))) {
        return;
      }

      final data = _toMap(transaction);

      data['syncStatus'] = SyncStatus.synced.name;
      data['synchronizedAt'] = _dateToString(DateTime.now());
      data['syncMessage'] = null;

      if (existing.isEmpty) {
        await txn.insert('transactions', data);
      } else {
        data.remove('uuid');

        await txn.update(
          'transactions',
          data,
          where: 'uuid = ? AND userUuid = ?',
          whereArgs: [
            transaction.uuid,
            transaction.userUuid,
          ],
        );
      }
    });
  }

  Map<String, dynamic> _toMap(
    FinancialTransaction transaction,
  ) {
    return {
      'uuid': transaction.uuid,
      'description': transaction.description,
      'amount': transaction.amount,
      'date': _dateToString(transaction.date),
      'type': transaction.type.name,
      'categoryUuid': transaction.categoryUuid,
      'userUuid': transaction.userUuid,
      'createdAt': _dateToString(transaction.createdAt),
      'updatedAt': _dateToString(transaction.updatedAt),
      'deletedAt': transaction.deletedAt == null
          ? null
          : _dateToString(transaction.deletedAt!),
      'syncStatus': transaction.syncStatus.name,
      'synchronizedAt': transaction.synchronizedAt == null
          ? null
          : _dateToString(transaction.synchronizedAt!),
      'syncMessage': transaction.syncMessage,
    };
  }

  FinancialTransaction _fromMap(Map<String, dynamic> map) {
    return FinancialTransaction(
      uuid: map['uuid'] as String,
      description: map['description'] as String?,
      amount: map['amount'] as int,
      date: DateTime.parse(map['date'] as String),
      type: TransactionType.values.byName(
        map['type'] as String,
      ),
      categoryUuid: map['categoryUuid'] as String,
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
