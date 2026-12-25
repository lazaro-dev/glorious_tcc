import 'package:glorious_tcc/features/inventory/entities/stock_movement.dart';

abstract class StockMovementRepository {
  Future<void> create(StockMovement movement);

  Future<void> update(StockMovement movement);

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

  /// Grava a versão recebida do servidor como sincronizada.
  ///
  /// Registros locais pendentes não são sobrescritos, exceto quando
  /// [replacingLocalUpdatedAt] coincide com a data de alteração local
  /// (versão que perdeu um conflito no envio e não foi editada depois).
  Future<void> upsertFromRemote(
    StockMovement movement, {
    DateTime? replacingLocalUpdatedAt,
  });

  Future<void> saveWithBalanceValidation(
    StockMovement movement,
  );

  /// Remove do dispositivo uma movimentação que o servidor ainda não aceitou
  /// (pendente ou rejeitada), validando o saldo local resultante.
  ///
  /// Como o servidor nunca registrou a movimentação, não há exclusão a
  /// sincronizar. Movimentações já sincronizadas não podem ser removidas:
  /// a correção é feita com uma nova movimentação de ajuste.
  Future<void> deleteUnsyncedWithBalanceValidation({
    required String uuid,
    required String userUuid,
  });
}
