import 'package:flutter_test/flutter_test.dart';
import 'package:glorious_tcc/core/enums/stock_movement_type.dart';
import 'package:glorious_tcc/core/enums/sync_status.dart';
import 'package:glorious_tcc/features/inventory/entities/product.dart';

import '../../support/app_test_harness.dart';

// Testes automatizados do aplicativo (TA04–TA07): regras locais das
// movimentações de estoque, executadas sem conexão com o servidor.

void main() {
  late AppTestHarness app;
  late Product product;

  setUp(() async {
    app = await AppTestHarness.create();
    product = await app.productService.create(name: 'Ração', unit: 'kg');
  });

  tearDown(() => app.close());

  Future<String> register(StockMovementType type, double quantity) async {
    final movement = await app.movementService.create(
      productUuid: product.uuid,
      type: type,
      quantity: quantity,
      date: DateTime.utc(2026, 12, 9),
    );

    return movement.uuid;
  }

  test(
      'TA04 – movimentações registradas sem conexão ficam pendentes e '
      'compõem o saldo provisório', () async {
    await register(StockMovementType.entry, 10);
    await register(StockMovementType.exit, 4);

    final pending = await app.movements.findPending(app.userUuid);

    expect(pending, hasLength(2));
    expect(pending.every((m) => m.syncStatus == SyncStatus.pending), isTrue);
    expect(await app.balance(product.uuid), 6);
    // Nenhuma requisição foi feita ao servidor.
    expect(app.server.pushedBatches, isEmpty);
  });

  test('TA05 – uma saída acima do saldo local é impedida no dispositivo',
      () async {
    await register(StockMovementType.entry, 3);

    await expectLater(
      register(StockMovementType.exit, 5),
      throwsA(
        isA<StateError>().having(
          (e) => e.message,
          'message',
          'Estoque insuficiente para realizar esta operação.',
        ),
      ),
    );

    expect(await app.balance(product.uuid), 3);
    expect(await app.movements.findPending(app.userUuid), hasLength(1));
  });

  test(
      'TA06 – uma movimentação sincronizada não pode ser alterada nem '
      'excluída no aplicativo', () async {
    final entry = await register(StockMovementType.entry, 10);
    await app.syncService.synchronize();

    final synced = await app.movementService.findByUuid(entry);
    expect(synced!.syncStatus, SyncStatus.synced);

    await expectLater(
      app.movementService.update(
        uuid: entry,
        productUuid: product.uuid,
        type: StockMovementType.entry,
        quantity: 50,
        date: synced.date,
      ),
      throwsA(isA<StateError>()),
    );
    await expectLater(
      app.movementService.delete(entry),
      throwsA(isA<StateError>()),
    );

    final unchanged = await app.movementService.findByUuid(entry);
    expect(unchanged!.quantity, 10);
    expect(unchanged.syncStatus, SyncStatus.synced);
    expect(await app.balance(product.uuid), 10);
    expect(await app.movements.findPending(app.userUuid), isEmpty);
  });

  test(
      'TA07 – a exclusão de uma movimentação ainda não sincronizada a '
      'remove do dispositivo, sem enviá-la ao servidor', () async {
    final entry = await register(StockMovementType.entry, 10);
    final exit = await register(StockMovementType.exit, 8);

    // Excluir a entrada deixaria o saldo negativo.
    await expectLater(
      app.movementService.delete(entry),
      throwsA(isA<StateError>()),
    );

    await app.movementService.delete(exit);

    expect(await app.movements.findByUuid(uuid: exit, userUuid: app.userUuid),
        isNull);
    expect(await app.balance(product.uuid), 10);

    await app.syncService.synchronize();

    final sentUuids =
        app.server.pushedBatches.single.map((change) => change.uuid);
    expect(sentUuids, containsAll([product.uuid, entry]));
    expect(sentUuids, isNot(contains(exit)));
  });
}
