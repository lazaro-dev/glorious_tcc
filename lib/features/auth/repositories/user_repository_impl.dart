
import 'package:glorious_tcc/data/database/sqflite_database.dart';
import 'package:glorious_tcc/features/auth/entities/user.dart';

import 'user_repository.dart';

class UserRepositoryImpl implements UserRepository {
  final SqfliteDatabase _database;

  UserRepositoryImpl({
    SqfliteDatabase? database,
  }) : _database = database ?? SqfliteDatabase.instance;

  @override
  Future<void> save(User user) async {
    final db = await _database.database;

    await db.transaction((txn) async {
      final existing = await txn.query(
        'users',
        where: 'uuid = ?',
        whereArgs: [user.uuid],
        limit: 1,
      );

      if (existing.isEmpty) {
        await txn.insert(
          'users',
          _toMap(user),
        );
      } else {
        await txn.update(
          'users',
          {
            'name': user.name,
            'email': user.email,
          },
          where: 'uuid = ?',
          whereArgs: [user.uuid],
        );
      }
    });
  }


  @override
  Future<User?> findByUuid(String uuid) async {
    final db = await _database.database;

    final result = await db.query(
      'users',
      where: 'uuid = ?',
      whereArgs: [uuid],
      limit: 1,
    );

    if (result.isEmpty) return null;

    return _fromMap(result.first);
  }

  @override
  Future<User?> findByEmail(String email) async {
    final db = await _database.database;

    final result = await db.query(
      'users',
      where: 'email = ?',
      whereArgs: [email],
      limit: 1,
    );

    if (result.isEmpty) return null;

    return _fromMap(result.first);
  }

  @override
  Future<List<User>> findAll() async {
    final db = await _database.database;

    final result = await db.query(
      'users',
      orderBy: 'name ASC',
    );

    return result.map(_fromMap).toList();
  }

  @override
  Future<void> delete(String uuid) async {
    final db = await _database.database;

    await db.transaction((txn) async {
      // Remove primeiro os registros dependentes.
      await txn.delete(
        'stock_movements',
        where: 'userUuid = ?',
        whereArgs: [uuid],
      );

      await txn.delete(
        'transactions',
        where: 'userUuid = ?',
        whereArgs: [uuid],
      );

      await txn.delete(
        'products',
        where: 'userUuid = ?',
        whereArgs: [uuid],
      );

      await txn.delete(
        'transaction_categories',
        where: 'userUuid = ?',
        whereArgs: [uuid],
      );

      await txn.delete(
        'users',
        where: 'uuid = ?',
        whereArgs: [uuid],
      );
    });
  }

  Map<String, dynamic> _toMap(User user) {
    return {
      'uuid': user.uuid,
      'name': user.name,
      'email': user.email,
      'createdAt': user.createdAt.toUtc().toIso8601String(),
    };
  }

  User _fromMap(Map<String, dynamic> map) {
    return User(
      uuid: map['uuid'] as String,
      name: map['name'] as String,
      email: map['email'] as String,
      createdAt: DateTime.parse(map['createdAt'] as String),
    );
  }
}
