import 'dart:math';

import 'package:glorious_tcc/core/enums/stock_movement_type.dart';
import 'package:glorious_tcc/core/enums/sync_status.dart';
import 'package:glorious_tcc/core/enums/transaction_type.dart';
import 'package:glorious_tcc/core/services/session_service.dart';
import 'package:glorious_tcc/core/sync/entities/sync_change.dart';
import 'package:glorious_tcc/core/sync/entities/sync_response.dart';
import 'package:glorious_tcc/core/sync/repositories/sync_repository.dart';
import 'package:glorious_tcc/core/sync/storage/sync_cursor_storage.dart';
import 'package:glorious_tcc/features/categories/entities/category.dart';
import 'package:glorious_tcc/features/categories/repositories/category_repository.dart';

import 'package:glorious_tcc/features/financial/entities/financial_transaction.dart';
import 'package:glorious_tcc/features/financial/repositories/financial_transaction_repository.dart';

import 'package:glorious_tcc/features/inventory/entities/product.dart';
import 'package:glorious_tcc/features/inventory/entities/stock_movement.dart';
import 'package:glorious_tcc/features/inventory/repositories/product_repository.dart';
import 'package:glorious_tcc/features/inventory/repositories/stock_movement_repository.dart';

class SyncService {
  /// Quantidade máxima de alterações por requisição de envio aceita pela
  /// API (validação `changes.max(100)` do servidor).
  static const int maxChangesPerRequest = 100;

  final SyncRepository _syncRepository;
  final CategoryRepository _categoryRepository;
  final FinancialTransactionRepository _transactionRepository;
  final ProductRepository _productRepository;
  final StockMovementRepository _stockMovementRepository;
  final SessionService _sessionService;
  final SyncCursorStorage _cursorStorage;

  SyncService({
    required SyncRepository syncRepository,
    required CategoryRepository categoryRepository,
    required FinancialTransactionRepository transactionRepository,
    required ProductRepository productRepository,
    required StockMovementRepository stockMovementRepository,
    required SessionService sessionService,
    required SyncCursorStorage cursorStorage,
  })  : _syncRepository = syncRepository,
        _categoryRepository = categoryRepository,
        _transactionRepository = transactionRepository,
        _productRepository = productRepository,
        _stockMovementRepository = stockMovementRepository,
        _sessionService = sessionService,
        _cursorStorage = cursorStorage;

  Future<void> synchronize() async {
    if (!_sessionService.isOnline) {
      throw StateError(
        'A sincronização exige uma sessão online.',
      );
    }

    await pushPendingChanges();
    await pullRemoteChanges();
  }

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

    // 3. Envia as alterações em lotes de até [maxChangesPerRequest], o
    // limite aceito pela API. Os lotes seguem a ordem de dependência, de
    // modo que categorias e produtos chegam antes dos registros que os
    // referenciam.
    for (var start = 0; start < changes.length; start += maxChangesPerRequest) {
      final batch = changes.sublist(
        start,
        min(start + maxChangesPerRequest, changes.length),
      );

      final response = await _syncRepository.push(changes: batch);

      // 4. Atualiza localmente somente os registros confirmados pelo
      // servidor. Um lote confirmado não é reenviado se um lote seguinte
      // falhar.
      await _processPushResponse(response, batch);
    }
  }

  Future<void> pullRemoteChanges() async {
    final userUuid = _sessionService.requireCurrentUserUuid;

    var cursor = await _cursorStorage.read(userUuid) ?? '0';

    while (true) {
      final response = await _syncRepository.pull(
        cursor: cursor,
        limit: 100,
      );

      for (final change in response.changes) {
        await _applyRemoteChange(
          entity: change.entity,
          uuid: change.uuid,
          data: change.data,
          userUuid: userUuid,
        );
      }

      // O cursor só avança depois de aplicar toda a página.
      await _cursorStorage.save(
        userUuid: userUuid,
        cursor: response.nextCursor.toString(),
      );

      cursor = response.nextCursor.toString();

      if (!response.hasMore) break;
    }
  }

  /// Grava localmente uma versão vinda do servidor, seja do pull ou da
  /// resposta de conflito do push. Com [replacingLocalUpdatedAt], substitui
  /// a versão local pendente que perdeu o conflito, desde que ela não tenha
  /// sido editada durante a sincronização.
  Future<void> _applyRemoteChange({
    required String entity,
    required String uuid,
    required Map<String, dynamic> data,
    required String userUuid,
    DateTime? replacingLocalUpdatedAt,
  }) async {
    switch (entity) {
      case 'category':
        await _categoryRepository.upsertFromRemote(
          Category(
            uuid: uuid,
            name: data['name'] as String,
            type: TransactionType.values.byName(
              data['type'] as String,
            ),
            userUuid: userUuid,
            createdAt: _parseDate(data['createdAt'])!,
            updatedAt: _parseDate(data['updatedAt'])!,
            deletedAt: _parseDate(data['deletedAt']),
            syncStatus: SyncStatus.synced,
            synchronizedAt: DateTime.now().toUtc(),
          ),
          replacingLocalUpdatedAt: replacingLocalUpdatedAt,
        );
        break;

      case 'product':
        await _productRepository.upsertFromRemote(
          Product(
            uuid: uuid,
            name: data['name'] as String,
            description: data['description'] as String?,
            unit: data['unit'] as String,
            userUuid: userUuid,
            createdAt: _parseDate(data['createdAt'])!,
            updatedAt: _parseDate(data['updatedAt'])!,
            deletedAt: _parseDate(data['deletedAt']),
            syncStatus: SyncStatus.synced,
            synchronizedAt: DateTime.now().toUtc(),
          ),
          replacingLocalUpdatedAt: replacingLocalUpdatedAt,
        );
        break;

      case 'financial_transaction':
        await _transactionRepository.upsertFromRemote(
          FinancialTransaction(
            uuid: uuid,
            description: data['description'] as String?,
            amount: (data['amount'] as num).toInt(),
            date: _parseDate(data['date'])!,
            type: TransactionType.values.byName(
              data['type'] as String,
            ),
            categoryUuid: data['categoryUuid'] as String,
            userUuid: userUuid,
            createdAt: _parseDate(data['createdAt'])!,
            updatedAt: _parseDate(data['updatedAt'])!,
            deletedAt: _parseDate(data['deletedAt']),
            syncStatus: SyncStatus.synced,
            synchronizedAt: DateTime.now().toUtc(),
          ),
          replacingLocalUpdatedAt: replacingLocalUpdatedAt,
        );
        break;

      case 'stock_movement':
        await _stockMovementRepository.upsertFromRemote(
          StockMovement(
            uuid: uuid,
            productUuid: data['productUuid'] as String,
            type: StockMovementType.values.byName(
              data['type'] as String,
            ),
            quantity: (data['quantity'] as num).toDouble(),
            description: data['description'] as String?,
            date: _parseDate(data['date'])!,
            userUuid: userUuid,
            createdAt: _parseDate(data['createdAt'])!,
            updatedAt: _parseDate(data['updatedAt'])!,
            deletedAt: _parseDate(data['deletedAt']),
            syncStatus: SyncStatus.synced,
            synchronizedAt: DateTime.now().toUtc(),
          ),
          replacingLocalUpdatedAt: replacingLocalUpdatedAt,
        );
        break;

      default:
        throw UnsupportedError(
          'Entidade de sincronização desconhecida: $entity',
        );
    }
  }

  DateTime? _parseDate(dynamic value) {
    if (value == null) return null;

    return DateTime.parse(value as String).toUtc();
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
      for (final change in changes) '${change.entity}:${change.uuid}': change,
    };

    final userUuid = _sessionService.requireCurrentUserUuid;

    for (final result in response.results) {
      final key = '${result.entity}:${result.uuid}';
      final change = changesByKey[key];

      if (change == null) continue;

      if (result.isRejected) {
        // Movimentação de estoque já aceita (imutável): o servidor devolve a
        // versão que registrou, e ela substitui a local. Assim, a alteração
        // recusada não faz o saldo do dispositivo divergir do servidor.
        final serverData = result.serverData;

        if (serverData != null) {
          await _applyRemoteChange(
            entity: result.entity,
            uuid: result.uuid,
            data: serverData,
            userUuid: userUuid,
            replacingLocalUpdatedAt: change.updatedAt,
          );

          continue;
        }

        final message = result.message;

        switch (result.entity) {
          case 'category':
            await _categoryRepository.markAsRejected(
              uuid: result.uuid,
              userUuid: userUuid,
              expectedUpdatedAt: change.updatedAt,
              message: message,
            );
            break;

          case 'product':
            await _productRepository.markAsRejected(
              uuid: result.uuid,
              userUuid: userUuid,
              expectedUpdatedAt: change.updatedAt,
              message: message,
            );
            break;

          case 'financial_transaction':
            await _transactionRepository.markAsRejected(
              uuid: result.uuid,
              userUuid: userUuid,
              expectedUpdatedAt: change.updatedAt,
              message: message,
            );
            break;

          case 'stock_movement':
            await _stockMovementRepository.markAsRejected(
              uuid: result.uuid,
              userUuid: userUuid,
              expectedUpdatedAt: change.updatedAt,
              message: message,
            );
            break;
        }

        continue;
      }

      // Conflito: a versão do servidor prevaleceu (Last Write Wins).
      // Ela substitui a versão local, que deixa de ficar pendente.
      if (result.isConflict) {
        final serverData = result.serverData;

        if (serverData != null) {
          await _applyRemoteChange(
            entity: result.entity,
            uuid: result.uuid,
            data: serverData,
            userUuid: userUuid,
            replacingLocalUpdatedAt: change.updatedAt,
          );
        }

        continue;
      }

      if (!result.isSynced) continue;

      final synchronizedAt = result.synchronizedAt ?? DateTime.now().toUtc();

      switch (result.entity) {
        case 'category':
          await _categoryRepository.markAsSynced(
            uuid: result.uuid,
            userUuid: userUuid,
            expectedUpdatedAt: change.updatedAt,
            synchronizedAt: synchronizedAt,
          );
          break;

        case 'product':
          await _productRepository.markAsSynced(
            uuid: result.uuid,
            userUuid: userUuid,
            expectedUpdatedAt: change.updatedAt,
            synchronizedAt: synchronizedAt,
          );
          break;

        case 'financial_transaction':
          await _transactionRepository.markAsSynced(
            uuid: result.uuid,
            userUuid: userUuid,
            expectedUpdatedAt: change.updatedAt,
            synchronizedAt: synchronizedAt,
          );
          break;

        case 'stock_movement':
          await _stockMovementRepository.markAsSynced(
            uuid: result.uuid,
            userUuid: userUuid,
            expectedUpdatedAt: change.updatedAt,
            synchronizedAt: synchronizedAt,
          );
          break;
      }
    }
  }
}
