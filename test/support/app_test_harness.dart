import 'package:glorious_tcc/core/services/session_service.dart';
import 'package:glorious_tcc/core/sync/entities/sync_change.dart';
import 'package:glorious_tcc/core/sync/entities/sync_pull_response.dart';
import 'package:glorious_tcc/core/sync/entities/sync_remote_change.dart';
import 'package:glorious_tcc/core/sync/entities/sync_response.dart';
import 'package:glorious_tcc/core/sync/entities/sync_result.dart';
import 'package:glorious_tcc/core/sync/repositories/sync_repository.dart';
import 'package:glorious_tcc/core/sync/services/sync_service.dart';
import 'package:glorious_tcc/core/sync/storage/sync_cursor_storage_impl.dart';
import 'package:glorious_tcc/data/database/sqflite_database.dart';
import 'package:glorious_tcc/features/auth/entities/auth_session.dart';
import 'package:glorious_tcc/features/auth/entities/user.dart';
import 'package:glorious_tcc/features/auth/repositories/user_repository_impl.dart';
import 'package:glorious_tcc/features/categories/repositories/category_repository_impl.dart';
import 'package:glorious_tcc/features/categories/services/category_service.dart';
import 'package:glorious_tcc/features/financial/repositories/financial_transaction_repository_impl.dart';
import 'package:glorious_tcc/features/inventory/repositories/product_repository_impl.dart';
import 'package:glorious_tcc/features/inventory/repositories/stock_movement_repository_impl.dart';
import 'package:glorious_tcc/features/inventory/services/product_service.dart';
import 'package:glorious_tcc/features/inventory/services/stock_movement_service.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Abre um banco SQLite em memória com o mesmo esquema do aplicativo.
Future<SqfliteDatabase> openTestDatabase() async {
  sqfliteFfiInit();

  final db = await databaseFactoryFfi.openDatabase(
    inMemoryDatabasePath,
    options: OpenDatabaseOptions(
      version: 1,
      singleInstance: false,
      onConfigure: (db) => db.execute('PRAGMA foreign_keys = ON'),
      onCreate: (db, _) => SqfliteDatabase.createSchema(db),
    ),
  );

  return SqfliteDatabase.forTesting(db);
}

/// Servidor de sincronização simulado.
///
/// Guarda os lotes recebidos no envio (push) e mantém um registro de
/// eventos, como a tabela SyncEvent da API, que o aplicativo recupera no
/// recebimento (pull). Por padrão aceita todas as alterações; cada teste
/// pode decidir o resultado de uma alteração com [decide].
class FakeSyncServer implements SyncRepository {
  final List<List<SyncChange>> pushedBatches = [];
  final List<SyncRemoteChange> events = [];

  /// Devolve o resultado de uma alteração, ou `null` para aceitá-la.
  SyncResult? Function(SyncChange change)? decide;

  /// Executado depois de o servidor processar o lote e antes de a resposta
  /// chegar ao aplicativo (por exemplo, para editar um registro durante a
  /// sincronização).
  Future<void> Function()? beforeResponse;

  /// Simula a perda da resposta: o servidor processa o próximo lote, mas
  /// o aplicativo recebe uma falha de comunicação.
  bool loseNextResponse = false;

  @override
  Future<SyncResponse> push({required List<SyncChange> changes}) async {
    // Mesmo limite da API: lotes com mais de 100 alterações recebem 422.
    if (changes.isEmpty || changes.length > 100) {
      throw Exception('HTTP 422: o lote deve ter de 1 a 100 alterações.');
    }

    pushedBatches.add(changes);

    final results = <SyncResult>[];

    for (final change in changes) {
      final result = decide?.call(change) ?? _accept(change);

      if (result.isSynced) {
        events.add(
          SyncRemoteChange(
            entity: change.entity,
            uuid: change.uuid,
            data: Map<String, dynamic>.from(change.data),
          ),
        );
      }

      results.add(result);
    }

    await beforeResponse?.call();

    if (loseNextResponse) {
      loseNextResponse = false;
      throw Exception('Falha de comunicação simulada.');
    }

    return SyncResponse(results: results);
  }

  /// Registra um evento criado por outro dispositivo.
  void addRemoteEvent(String entity, String uuid, Map<String, dynamic> data) {
    events.add(SyncRemoteChange(entity: entity, uuid: uuid, data: data));
  }

  SyncResult _accept(SyncChange change) {
    return SyncResult(
      entity: change.entity,
      uuid: change.uuid,
      status: 'synced',
      synchronizedAt: DateTime.now().toUtc(),
    );
  }

  @override
  Future<SyncPullResponse> pull({String? cursor, int limit = 100}) async {
    final start = int.parse(cursor ?? '0');
    final page = events.skip(start).take(limit).toList();
    final nextCursor = start + page.length;

    return SyncPullResponse(
      changes: page,
      nextCursor: nextCursor,
      hasMore: nextCursor < events.length,
    );
  }
}

/// Monta os serviços reais do aplicativo sobre o banco em memória e o
/// servidor simulado, com um usuário autenticado online.
class AppTestHarness {
  final SqfliteDatabase database;
  final User user;
  final SessionService session;
  final FakeSyncServer server;
  final CategoryRepositoryImpl categories;
  final FinancialTransactionRepositoryImpl transactions;
  final ProductRepositoryImpl products;
  final StockMovementRepositoryImpl movements;
  final SyncCursorStorageImpl cursors;
  final CategoryService categoryService;
  final ProductService productService;
  final StockMovementService movementService;
  final SyncService syncService;

  AppTestHarness._({
    required this.database,
    required this.user,
    required this.session,
    required this.server,
    required this.categories,
    required this.transactions,
    required this.products,
    required this.movements,
    required this.cursors,
    required this.categoryService,
    required this.productService,
    required this.movementService,
    required this.syncService,
  });

  static Future<AppTestHarness> create() async {
    final database = await openTestDatabase();

    final user = User(
      uuid: 'b6f1c0de-0000-4000-8000-000000000001',
      name: 'Usuário Teste',
      email: 'usuario@teste.com',
      createdAt: DateTime.utc(2026, 12, 1),
    );

    await UserRepositoryImpl(database: database).save(user);

    final session = SessionService()
      ..startOnlineSession(AuthSession(user: user, accessToken: 'token'));

    final server = FakeSyncServer();
    final categories = CategoryRepositoryImpl(database: database);
    final transactions = FinancialTransactionRepositoryImpl(database: database);
    final products = ProductRepositoryImpl(database: database);
    final movements = StockMovementRepositoryImpl(database: database);
    final cursors = SyncCursorStorageImpl(database: database);

    return AppTestHarness._(
      database: database,
      user: user,
      session: session,
      server: server,
      categories: categories,
      transactions: transactions,
      products: products,
      movements: movements,
      cursors: cursors,
      categoryService: CategoryService(
        repository: categories,
        sessionService: session,
      ),
      productService: ProductService(
        repository: products,
        sessionService: session,
      ),
      movementService: StockMovementService(
        movementRepository: movements,
        productRepository: products,
        sessionService: session,
      ),
      syncService: SyncService(
        syncRepository: server,
        categoryRepository: categories,
        transactionRepository: transactions,
        productRepository: products,
        stockMovementRepository: movements,
        sessionService: session,
        cursorStorage: cursors,
      ),
    );
  }

  String get userUuid => user.uuid;

  Future<double> balance(String productUuid) {
    return movements.calculateBalance(
      productUuid: productUuid,
      userUuid: userUuid,
    );
  }

  Future<void> close() async {
    final db = await database.database;
    await db.close();
  }
}
