import 'package:glorious_tcc/core/enums/transaction_type.dart';
import 'package:glorious_tcc/features/categories/entities/category.dart';

abstract class CategoryRepository {
  Future<void> create(Category category);

  Future<void> update(Category category);

  Future<void> softDelete({
    required String uuid,
    required String userUuid,
    required DateTime deletedAt,
  });

  Future<Category?> findByUuid({
    required String uuid,
    required String userUuid,
  });

  Future<List<Category>> findAll({
    required String userUuid,
    TransactionType? type,
    bool includeDeleted = false,
  });

  Future<List<Category>> findPending(String userUuid);

  Future<void> markAsSynced({
    required String uuid,
    required String userUuid,
    required DateTime expectedUpdatedAt,
    required DateTime synchronizedAt,
  });

  Future<void> markAsRejected({
    required String uuid,
    required String userUuid,
    required DateTime expectedUpdatedAt,
    required String? message,
  });

  Future<void> upsertFromRemote(Category category);
}
