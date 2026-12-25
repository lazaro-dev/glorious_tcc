import 'package:flutter_test/flutter_test.dart';
import 'package:glorious_tcc/core/enums/stock_movement_type.dart';
import 'package:glorious_tcc/core/enums/sync_status.dart';
import 'package:glorious_tcc/core/enums/transaction_type.dart';
import 'package:glorious_tcc/core/sync/entities/sync_result.dart';
import 'package:glorious_tcc/features/financial/services/financial_transaction_service.dart';
import 'package:glorious_tcc/features/inventory/entities/product.dart';

import '../../support/app_test_harness.dart';

// Testes automatizados do aplicativo (TA08–TA13): processamento das
// respostas do servidor no envio (push) e no recebimento (pull).

String iso(DateTime date) => date.toUtc().toIso8601String();

void main() {
  late AppTestHarness app;

  setUp(() async => app = await AppTestHarness.create());

  tearDown(() => app.close());

  Future<Product> syncedProduct() async {
    final product = await app.productService.create(name: 'Ração', unit: 'kg');
    await app.syncService.synchronize();
    return product;
  }

  Future<String> register(
    Product product,
    StockMovementType type,
    double quantity,
  ) async {
    final movement = await app.movementService.create(
      productUuid: product.uuid,
      type: type,
      quantity: quantity,
      date: DateTime.utc(2026, 12, 9),
    );

    return movement.uuid;
  }

  test(
      'TA08 – registros confirmados ficam sincronizados, e uma edição feita '
      'durante a sincronização continua pendente', () async {
    final category = await app.categoryService.create(
      name: 'Insumos',
      type: TransactionType.expense,
    );
    final product = await app.productService.create(name: 'Ração', unit: 'kg');

    // O usuário edita a categoria enquanto o lote está no servidor.
    app.server.beforeResponse = () async {
      app.server.beforeResponse = null;
      await Future<void>.delayed(const Duration(milliseconds: 5));
      await app.categoryService.update(
        uuid: category.uuid,
        name: 'Insumos agrícolas',
        type: TransactionType.expense,
      );
    };

    await app.syncService.synchronize();

    final savedProduct = await app.products
        .findByUuid(uuid: product.uuid, userUuid: app.userUuid);
    expect(savedProduct!.syncStatus, SyncStatus.synced);
    expect(savedProduct.synchronizedAt, isNotNull);

    final editedCategory = await app.categories
        .findByUuid(uuid: category.uuid, userUuid: app.userUuid);
    expect(editedCategory!.name, 'Insumos agrícolas');
    expect(editedCategory.syncStatus, SyncStatus.pending);

    // A edição é enviada na sincronização seguinte.
    await app.syncService.synchronize();

    expect(
        app.server.pushedBatches.last.single.data['name'], 'Insumos agrícolas');
    final syncedCategory = await app.categories
        .findByUuid(uuid: category.uuid, userUuid: app.userUuid);
    expect(syncedCategory!.syncStatus, SyncStatus.synced);
  });

  test(
      'TA09 – no conflito de edição (Last Write Wins), a versão do servidor '
      'substitui a versão local', () async {
    final category = await app.categoryService.create(
      name: 'Insumos',
      type: TransactionType.expense,
    );
    await app.syncService.synchronize();

    // Edição local, feita antes de outra mais recente já aceita no servidor.
    final local = await app.categoryService.update(
      uuid: category.uuid,
      name: 'Sementes',
      type: TransactionType.expense,
    );
    final serverUpdatedAt = local.updatedAt.add(const Duration(minutes: 10));

    app.server.decide = (change) => SyncResult(
          entity: change.entity,
          uuid: change.uuid,
          status: 'conflict',
          serverData: {
            'uuid': category.uuid,
            'name': 'Insumos agrícolas',
            'type': 'expense',
            'createdAt': iso(category.createdAt),
            'updatedAt': iso(serverUpdatedAt),
            'deletedAt': null,
          },
        );

    await app.syncService.synchronize();

    final saved = await app.categories
        .findByUuid(uuid: category.uuid, userUuid: app.userUuid);
    expect(saved!.name, 'Insumos agrícolas');
    expect(saved.updatedAt, serverUpdatedAt);
    expect(saved.syncStatus, SyncStatus.synced);
    expect(await app.categories.findPending(app.userUuid), isEmpty);
  });

  test(
      'TA10 – uma saída rejeitada por saldo insuficiente fica identificada, '
      'sai do saldo local e o saldo passa a ser o do servidor', () async {
    final product = await syncedProduct();
    await register(product, StockMovementType.entry, 10);
    await app.syncService.synchronize();

    // Outro dispositivo sincronizou antes uma saída de 7 unidades.
    app.server.addRemoteEvent('stock_movement', 'saida-do-dispositivo-a', {
      'productUuid': product.uuid,
      'type': 'exit',
      'quantity': 7,
      'description': null,
      'date': iso(DateTime.utc(2026, 12, 9, 9)),
      'createdAt': iso(DateTime.utc(2026, 12, 9, 9)),
      'updatedAt': iso(DateTime.utc(2026, 12, 9, 9)),
      'deletedAt': null,
    });

    // Este dispositivo registrou offline uma saída de 8: válida localmente.
    final exit = await register(product, StockMovementType.exit, 8);
    expect(await app.balance(product.uuid), 2);

    app.server.decide = (change) => change.uuid == exit
        ? SyncResult(
            entity: change.entity,
            uuid: change.uuid,
            status: 'rejected',
            reason: 'insufficient_stock',
            message: 'Saldo insuficiente para realizar esta saída.',
          )
        : null;

    await app.syncService.synchronize();

    final rejected = await app.movementService.findByUuid(exit);
    expect(rejected!.syncStatus, SyncStatus.rejected);
    expect(
        rejected.syncMessage, 'Saldo insuficiente para realizar esta saída.');

    // 10 de entrada menos os 7 aceitos do outro dispositivo.
    expect(await app.balance(product.uuid), 3);

    // A saída rejeitada continua sendo considerada nas novas tentativas.
    final pending = await app.movements.findPending(app.userUuid);
    expect(pending.map((m) => m.uuid), [exit]);
  });

  test(
      'TA11 – a saída rejeitada, corrigida para caber no saldo, volta a '
      'ficar pendente e é aceita na nova tentativa', () async {
    final product = await syncedProduct();
    await register(product, StockMovementType.entry, 3);
    await app.syncService.synchronize();

    final exit = await register(product, StockMovementType.exit, 3);
    app.server.decide = (change) => SyncResult(
          entity: change.entity,
          uuid: change.uuid,
          status: 'rejected',
          reason: 'insufficient_stock',
          message: 'Saldo insuficiente para realizar esta saída.',
        );
    await app.syncService.synchronize();
    expect((await app.movementService.findByUuid(exit))!.syncStatus,
        SyncStatus.rejected);

    // O saldo local sem a saída rejeitada é 3: uma correção para 5 é
    // impedida no dispositivo; para 2, é aceita.
    final rejected = await app.movementService.findByUuid(exit);
    await expectLater(
      app.movementService.update(
        uuid: exit,
        productUuid: product.uuid,
        type: StockMovementType.exit,
        quantity: 5,
        date: rejected!.date,
      ),
      throwsA(isA<StateError>()),
    );

    await app.movementService.update(
      uuid: exit,
      productUuid: product.uuid,
      type: StockMovementType.exit,
      quantity: 2,
      date: rejected.date,
    );
    expect((await app.movementService.findByUuid(exit))!.syncStatus,
        SyncStatus.pending);
    expect(await app.balance(product.uuid), 1);

    app.server.decide = null;
    await app.syncService.synchronize();

    expect(app.server.pushedBatches.last.single.data['quantity'], 2);
    expect((await app.movementService.findByUuid(exit))!.syncStatus,
        SyncStatus.synced);
    expect(await app.balance(product.uuid), 1);
  });

  test(
      'TA12 – quando o servidor recusa a alteração de uma movimentação já '
      'aceita, a versão do servidor é restaurada no dispositivo', () async {
    final product = await syncedProduct();
    final entry = await register(product, StockMovementType.entry, 10);

    // O servidor aceita a entrada, mas a resposta não chega ao aplicativo.
    app.server.loseNextResponse = true;
    await expectLater(app.syncService.synchronize(), throwsException);

    final original = Map<String, dynamic>.from(app.server.events.last.data);
    expect((await app.movementService.findByUuid(entry))!.syncStatus,
        SyncStatus.pending);

    // Ainda pendente no dispositivo, a entrada é corrigida para 50.
    final local = await app.movementService.findByUuid(entry);
    await app.movementService.update(
      uuid: entry,
      productUuid: product.uuid,
      type: StockMovementType.entry,
      quantity: 50,
      date: local!.date,
    );

    app.server.decide = (change) => change.uuid == entry
        ? SyncResult(
            entity: change.entity,
            uuid: change.uuid,
            status: 'rejected',
            reason: 'immutable_movement',
            message:
                'Uma movimentação já sincronizada não pode ser alterada ou '
                'excluída.',
            serverData: original,
          )
        : null;

    await app.syncService.synchronize();

    final restored = await app.movementService.findByUuid(entry);
    expect(restored!.quantity, 10);
    expect(restored.syncStatus, SyncStatus.synced);
    expect(await app.balance(product.uuid), 10);
    expect(await app.movements.findPending(app.userUuid), isEmpty);
  });

  test(
      'TA13 – o recebimento grava os registros de outro dispositivo como '
      'sincronizados, sem sobrescrever edições locais pendentes', () async {
    final created = iso(DateTime.utc(2026, 12, 9, 8));

    app.server
      ..addRemoteEvent('category', 'categoria-remota', {
        'name': 'Vendas',
        'type': 'income',
        'createdAt': created,
        'updatedAt': created,
        'deletedAt': null,
      })
      ..addRemoteEvent('financial_transaction', 'lancamento-remoto', {
        'description': 'Venda de mel',
        'amount': 4500,
        'date': created,
        'type': 'income',
        'categoryUuid': 'categoria-remota',
        'createdAt': created,
        'updatedAt': created,
        'deletedAt': null,
      })
      ..addRemoteEvent('product', 'produto-remoto', {
        'name': 'Milho',
        'description': null,
        'unit': 'kg',
        'createdAt': created,
        'updatedAt': created,
        'deletedAt': null,
      })
      ..addRemoteEvent('stock_movement', 'entrada-remota', {
        'productUuid': 'produto-remoto',
        'type': 'entry',
        'quantity': 25,
        'description': null,
        'date': created,
        'createdAt': created,
        'updatedAt': created,
        'deletedAt': null,
      });

    await app.syncService.synchronize();

    final transaction = await app.transactions
        .findByUuid(uuid: 'lancamento-remoto', userUuid: app.userUuid);
    expect(transaction!.categoryUuid, 'categoria-remota');
    expect(transaction.syncStatus, SyncStatus.synced);
    expect(await app.balance('produto-remoto'), 25);
    expect(await app.cursors.read(app.userUuid), '4');

    // Uma edição local ainda pendente não é sobrescrita por uma versão
    // remota recebida depois dela.
    await app.categoryService.update(
      uuid: 'categoria-remota',
      name: 'Vendas na feira',
      type: TransactionType.income,
    );
    app.server.addRemoteEvent('category', 'categoria-remota', {
      'name': 'Vendas (versão antiga)',
      'type': 'income',
      'createdAt': created,
      'updatedAt': iso(DateTime.utc(2026, 12, 9, 9)),
      'deletedAt': null,
    });

    await app.syncService.pullRemoteChanges();

    final category = await app.categories
        .findByUuid(uuid: 'categoria-remota', userUuid: app.userUuid);
    expect(category!.name, 'Vendas na feira');
    expect(category.syncStatus, SyncStatus.pending);
    expect(await app.cursors.read(app.userUuid), '5');
  });

  test(
      'TA14 – após um longo período sem conexão, as alterações pendentes são '
      'enviadas em lotes de até 100, na ordem de dependência', () async {
    // 150 transações financeiras dependem de uma categoria; 79 movimentações, de um
    // produto: 231 alterações pendentes.
    final category = await app.categoryService.create(
      name: 'Insumos',
      type: TransactionType.expense,
    );
    final product = await app.productService.create(name: 'Ração', unit: 'kg');
    final financial = FinancialTransactionService(
      transactionRepository: app.transactions,
      categoryRepository: app.categories,
      sessionService: app.session,
    );

    for (var i = 0; i < 150; i++) {
      await financial.create(
        amount: 1000 + i,
        date: DateTime.utc(2026, 12, 9),
        type: TransactionType.expense,
        categoryUuid: category.uuid,
      );
    }

    for (var i = 0; i < 79; i++) {
      await register(product, StockMovementType.entry, 1);
    }

    await app.syncService.synchronize();

    final batches = app.server.pushedBatches;
    expect(batches.map((batch) => batch.length), [100, 100, 31]);
    expect(batches.first.take(2).map((change) => change.entity),
        ['category', 'product']);
    expect(app.server.events, hasLength(231));

    expect(await app.categories.findPending(app.userUuid), isEmpty);
    expect(await app.products.findPending(app.userUuid), isEmpty);
    expect(await app.transactions.findPending(app.userUuid), isEmpty);
    expect(await app.movements.findPending(app.userUuid), isEmpty);
    expect(await app.balance(product.uuid), 79);
  });
}
