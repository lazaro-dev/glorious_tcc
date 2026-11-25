
import 'package:glorious_tcc/core/services/session_service.dart';
import 'package:glorious_tcc/core/sync/entities/sync_change.dart';
import 'package:glorious_tcc/core/sync/entities/sync_response.dart';
import 'package:glorious_tcc/core/sync/repositories/sync_repository.dart';
import 'package:glorious_tcc/features/categories/entities/category.dart';
import 'package:glorious_tcc/features/categories/repositories/category_repository.dart';

import 'package:glorious_tcc/features/financial/entities/financial_transaction.dart';
import 'package:glorious_tcc/features/financial/repositories/financial_transaction_repository.dart';

import 'package:glorious_tcc/features/inventory/entities/product.dart';
import 'package:glorious_tcc/features/inventory/entities/stock_movement.dart';
import 'package:glorious_tcc/features/inventory/repositories/product_repository.dart';
import 'package:glorious_tcc/features/inventory/repositories/stock_movement_repository.dart';

class SyncService {
  final SyncRepository _syncRepository;
  final CategoryRepository _categoryRepository;
  final FinancialTransactionRepository _transactionRepository;
  final ProductRepository _productRepository;
  final StockMovementRepository _stockMovementRepository;
  final SessionService _sessionService;

  SyncService({
    required SyncRepository syncRepository,
    required CategoryRepository categoryRepository,
    required FinancialTransactionRepository transactionRepository,
    required ProductRepository productRepository,
    required StockMovementRepository stockMovementRepository,
    required SessionService sessionService,
  })  : _syncRepository = syncRepository,
        _categoryRepository = categoryRepository,
        _transactionRepository = transactionRepository,
        _productRepository = productRepository,
        _stockMovementRepository = stockMovementRepository,
        _sessionService = sessionService;

  Future<void> pushPendingChanges() async {
    final userUuid = _sessionService.requireCurrentUserUuid;

    // 1. Busca alterações pendentes na ordem de dependência.
    final categories = await _categoryRepository.findPending(userUuid);
    final products = await _productRepository.findPending(userUuid);
    final transactions = await _transactionRepository.findPending(userUuid);
    final movements = await _stockMovementRepository.findPending(userUuid);

    // 2. Converte os registros em alterações de sincronização.
    final changes = <SyncChange>[
      ...categories.map(_categoryToChange),
      ...products.map(_productToChange),
      ...transactions.map(_transactionToChange),
      ...movements.map(_movementToChange),
    ];

    if (changes.isEmpty) return;

    // 3. Envia as alterações para a API.
    final response = await _syncRepository.push(changes: changes);

    if (!response.success) {
      throw StateError('Não foi possível enviar as alterações.');
    }

    // 4. Atualiza localmente somente os registros confirmados pelo servidor.
    await _processPushResponse(response, changes);
  }

  SyncChange _categoryToChange(Category category) {
    return SyncChange(
      entity: 'category',
      operation: 'upsert',
      uuid: category.uuid,
      updatedAt: category.updatedAt,
      data: {
        'name': category.name,
        'type': category.type.name,
        'createdAt': _dateToJson(category.createdAt),
        'updatedAt': _dateToJson(category.updatedAt),
        'deletedAt': _dateToJson(category.deletedAt),
      },
    );
  }

  SyncChange _productToChange(Product product) {
    return SyncChange(
      entity: 'product',
      operation: 'upsert',
      uuid: product.uuid,
      updatedAt: product.updatedAt,
      data: {
        'name': product.name,
        'description': product.description,
        'unit': product.unit,
        'createdAt': _dateToJson(product.createdAt),
        'updatedAt': _dateToJson(product.updatedAt),
        'deletedAt': _dateToJson(product.deletedAt),
      },
    );
  }

  SyncChange _transactionToChange(
    FinancialTransaction transaction,
  ) {
    return SyncChange(
      entity: 'financial_transaction',
      operation: 'upsert',
      uuid: transaction.uuid,
      updatedAt: transaction.updatedAt,
      data: {
        'description': transaction.description,
        'amount': transaction.amount,
        'date': _dateToJson(transaction.date),
        'type': transaction.type.name,
        'categoryUuid': transaction.categoryUuid,
        'createdAt': _dateToJson(transaction.createdAt),
        'updatedAt': _dateToJson(transaction.updatedAt),
        'deletedAt': _dateToJson(transaction.deletedAt),
      },
    );
  }

  SyncChange _movementToChange(StockMovement movement) {
    return SyncChange(
      entity: 'stock_movement',
      operation: 'upsert',
      uuid: movement.uuid,
      updatedAt: movement.updatedAt,
      data: {
        'productUuid': movement.productUuid,
        'type': movement.type.name,
        'quantity': movement.quantity,
        'description': movement.description,
        'date': _dateToJson(movement.date),
        'createdAt': _dateToJson(movement.createdAt),
        'updatedAt': _dateToJson(movement.updatedAt),
        'deletedAt': _dateToJson(movement.deletedAt),
      },
    );
  }

  String? _dateToJson(DateTime? date) {
    return date?.toUtc().toIso8601String();
  }

  Future<void> _processPushResponse(
    SyncResponse response,
    List<SyncChange> changes,
  ) async {
    final changesByKey = {
      for (final change in changes)
        '${change.entity}:${change.uuid}': change,
    };

    for (final result in response.results) {
      if (!result.isSynced) continue;

      final key = '${result.entity}:${result.uuid}';
      final change = changesByKey[key];

      if (change == null) continue;

      final synchronizedAt =
          result.synchronizedAt ?? DateTime.now().toUtc();

      switch (result.entity) {
        case 'category':
          await _categoryRepository.markAsSynced(
            uuid: result.uuid,
            userUuid: _sessionService.requireCurrentUserUuid,
            expectedUpdatedAt: change.updatedAt,
            synchronizedAt: synchronizedAt,
          );
          break;

        case 'product':
          await _productRepository.markAsSynced(
            uuid: result.uuid,
            userUuid: _sessionService.requireCurrentUserUuid,
            expectedUpdatedAt: change.updatedAt,
            synchronizedAt: synchronizedAt,
          );
          break;

        case 'financial_transaction':
          await _transactionRepository.markAsSynced(
            uuid: result.uuid,
            userUuid: _sessionService.requireCurrentUserUuid,
            expectedUpdatedAt: change.updatedAt,
            synchronizedAt: synchronizedAt,
          );
          break;

        case 'stock_movement':
          await _stockMovementRepository.markAsSynced(
            uuid: result.uuid,
            userUuid: _sessionService.requireCurrentUserUuid,
            expectedUpdatedAt: change.updatedAt,
            synchronizedAt: synchronizedAt,
          );
          break;
      }
    }
  }
}
