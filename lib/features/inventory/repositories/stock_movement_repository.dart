import 'package:glorious_tcc/features/inventory/entities/stock_movement.dart';

abstract class StockMovementRepository {
  Future<void> create(StockMovement movement);

  Future<void> update(StockMovement movement);

  Future<void> softDelete({
    required String uuid,
    required String userUuid,
    required DateTime deletedAt,
  });

  Future<StockMovement?> findByUuid({
    required String uuid,
    required String userUuid,
  });

  Future<List<StockMovement>> findAll({
    required String userUuid,
    String? productUuid,
    DateTime? startDate,
    DateTime? endDate,
    bool includeDeleted = false,
  });

  Future<List<StockMovement>> findPending(String userUuid);

  Future<double> calculateBalance({
    required String productUuid,
    required String userUuid,
  });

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

  Future<void> upsertFromRemote(StockMovement movement);

  Future<void> saveWithBalanceValidation(
    StockMovement movement,
  );

  Future<void> softDeleteWithBalanceValidation({
    required String uuid,
    required String userUuid,
    required DateTime deletedAt,
  });
}
