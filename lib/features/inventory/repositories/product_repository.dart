import 'package:glorious_tcc/features/inventory/entities/product.dart';

abstract class ProductRepository {
  Future<void> create(Product product);

  Future<void> update(Product product);

  Future<void> softDelete({
    required String uuid,
    required String userUuid,
    required DateTime deletedAt,
  });

  Future<Product?> findByUuid({
    required String uuid,
    required String userUuid,
  });

  Future<List<Product>> findAll({
    required String userUuid,
    bool includeDeleted = false,
  });

  Future<List<Product>> findPending(String userUuid);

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

  Future<void> upsertFromRemote(Product product);
}
