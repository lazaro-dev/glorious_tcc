import 'package:glorious_tcc/core/enums/stock_movement_type.dart';
import 'package:glorious_tcc/core/enums/sync_status.dart';
import 'package:glorious_tcc/core/services/session_service.dart';
import 'package:glorious_tcc/features/inventory/entities/stock_movement.dart';
import 'package:glorious_tcc/features/inventory/repositories/product_repository.dart';
import 'package:glorious_tcc/features/inventory/repositories/stock_movement_repository.dart';
import 'package:uuid/uuid.dart';

class StockMovementService {
  final StockMovementRepository _movementRepository;
  final ProductRepository _productRepository;
  final SessionService _sessionService;

  final Uuid _uuid = const Uuid();

  StockMovementService({
    required StockMovementRepository movementRepository,
    required ProductRepository productRepository,
    required SessionService sessionService,
  })  : _movementRepository = movementRepository,
        _productRepository = productRepository,
        _sessionService = sessionService;

  Future<StockMovement> create({
    required String productUuid,
    required StockMovementType type,
    required double quantity,
    required DateTime date,
    String? description,
  }) async {
    _validateQuantity(quantity);

    final userUuid = _sessionService.requireCurrentUserUuid;

    await _validateProduct(
      productUuid: productUuid,
      userUuid: userUuid,
    );

    final now = DateTime.now().toUtc();

    final movement = StockMovement(
      uuid: _uuid.v4(),
      productUuid: productUuid,
      type: type,
      quantity: quantity,
      description: _normalizeDescription(description),
      date: date.toUtc(),
      userUuid: userUuid,
      createdAt: now,
      updatedAt: now,
    );

    await _movementRepository.saveWithBalanceValidation(movement);

    return movement;
  }

  Future<StockMovement> update({
    required String uuid,
    required String productUuid,
    required StockMovementType type,
    required double quantity,
    required DateTime date,
    String? description,
  }) async {
    _validateQuantity(quantity);

    final userUuid = _sessionService.requireCurrentUserUuid;

    final existing = await _movementRepository.findByUuid(
      uuid: uuid,
      userUuid: userUuid,
    );

    if (existing == null || existing.isDeleted) {
      throw StateError('Movimentação de estoque não encontrada.');
    }

    _ensureNotSynchronized(existing, action: 'alteradas');

    await _validateProduct(
      productUuid: productUuid,
      userUuid: userUuid,
    );

    final updated = StockMovement(
      uuid: existing.uuid,
      productUuid: productUuid,
      type: type,
      quantity: quantity,
      description: _normalizeDescription(description),
      date: date.toUtc(),
      userUuid: existing.userUuid,
      createdAt: existing.createdAt,
      updatedAt: DateTime.now().toUtc(),
      syncStatus: SyncStatus.pending,
      synchronizedAt: null,
    );

    await _movementRepository.saveWithBalanceValidation(updated);

    return updated;
  }

  Future<void> delete(String uuid) async {
    final userUuid = _sessionService.requireCurrentUserUuid;

    final movement = await _movementRepository.findByUuid(
      uuid: uuid,
      userUuid: userUuid,
    );

    if (movement == null || movement.isDeleted) {
      throw StateError('Movimentação de estoque não encontrada.');
    }

    _ensureNotSynchronized(movement, action: 'excluídas');

    // Uma movimentação ainda não aceita pelo servidor é removida do
    // dispositivo: como o servidor nunca a registrou, não há exclusão
    // a sincronizar.
    await _movementRepository.deleteUnsyncedWithBalanceValidation(
      uuid: uuid,
      userUuid: userUuid,
    );
  }

  /// Movimentações aceitas pelo servidor são imutáveis (RN10). Correções
  /// são feitas com uma nova movimentação de ajuste.
  void _ensureNotSynchronized(
    StockMovement movement, {
    required String action,
  }) {
    if (movement.syncStatus == SyncStatus.synced) {
      throw StateError(
        'Movimentações já sincronizadas não podem ser $action. '
        'Para corrigir o saldo, registre uma movimentação de ajuste.',
      );
    }
  }

  Future<StockMovement?> findByUuid(String uuid) async {
    final userUuid = _sessionService.requireCurrentUserUuid;

    final movement = await _movementRepository.findByUuid(
      uuid: uuid,
      userUuid: userUuid,
    );

    if (movement == null || movement.isDeleted) {
      return null;
    }

    return movement;
  }

  Future<List<StockMovement>> findAll({
    String? productUuid,
    DateTime? startDate,
    DateTime? endDate,
  }) async {
    final userUuid = _sessionService.requireCurrentUserUuid;

    if (startDate != null && endDate != null && startDate.isAfter(endDate)) {
      throw ArgumentError(
        'A data inicial não pode ser posterior à data final.',
      );
    }

    if (productUuid != null) {
      await _validateProduct(
        productUuid: productUuid,
        userUuid: userUuid,
      );
    }

    return _movementRepository.findAll(
      userUuid: userUuid,
      productUuid: productUuid,
      startDate: startDate,
      endDate: endDate,
    );
  }

  Future<double> calculateBalance(String productUuid) async {
    final userUuid = _sessionService.requireCurrentUserUuid;

    await _validateProduct(
      productUuid: productUuid,
      userUuid: userUuid,
    );

    return _movementRepository.calculateBalance(
      productUuid: productUuid,
      userUuid: userUuid,
    );
  }

  Future<void> _validateProduct({
    required String productUuid,
    required String userUuid,
  }) async {
    final product = await _productRepository.findByUuid(
      uuid: productUuid,
      userUuid: userUuid,
    );

    if (product == null || product.isDeleted) {
      throw StateError('Produto não encontrado ou indisponível.');
    }
  }

  void _validateQuantity(double quantity) {
    if (!quantity.isFinite || quantity <= 0) {
      throw ArgumentError('A quantidade deve ser maior que zero.');
    }
  }

  String? _normalizeDescription(String? description) {
    final normalized = description?.trim();

    if (normalized == null || normalized.isEmpty) {
      return null;
    }

    return normalized;
  }
}
