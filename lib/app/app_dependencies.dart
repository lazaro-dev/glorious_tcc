import 'package:glorious_tcc/core/config/app_config.dart';
import 'package:glorious_tcc/core/network/api_client.dart';
import 'package:glorious_tcc/core/services/app_startup_service.dart';
import 'package:glorious_tcc/core/services/connectivity_service.dart';
import 'package:glorious_tcc/core/services/session_service.dart';
import 'package:glorious_tcc/core/sync/repositories/sync_repository.dart';
import 'package:glorious_tcc/core/sync/repositories/sync_repository_impl.dart';
import 'package:glorious_tcc/core/sync/services/sync_service.dart';
import 'package:glorious_tcc/core/sync/storage/sync_cursor_storage.dart';
import 'package:glorious_tcc/core/sync/storage/sync_cursor_storage_impl.dart';
import 'package:glorious_tcc/data/database/sqflite_database.dart';
import 'package:glorious_tcc/features/auth/controllers/auth_controller.dart';
import 'package:glorious_tcc/features/auth/repositories/auth_repository.dart';
import 'package:glorious_tcc/features/auth/repositories/auth_repository_impl.dart';
import 'package:glorious_tcc/features/auth/repositories/user_repository.dart';
import 'package:glorious_tcc/features/auth/repositories/user_repository_impl.dart';
import 'package:glorious_tcc/features/auth/services/auth_service.dart';
import 'package:glorious_tcc/features/auth/services/last_user_storage.dart';
import 'package:glorious_tcc/features/auth/services/last_user_storage_impl.dart';
import 'package:glorious_tcc/features/auth/services/local_auth_storage.dart';
import 'package:glorious_tcc/features/auth/services/local_auth_storage_impl.dart';
import 'package:glorious_tcc/features/auth/services/password_hasher.dart';
import 'package:glorious_tcc/features/auth/services/token_storage.dart';
import 'package:glorious_tcc/features/auth/services/token_storage_impl.dart';
import 'package:glorious_tcc/features/categories/controllers/category_controller.dart';
import 'package:glorious_tcc/features/categories/repositories/category_repository.dart';
import 'package:glorious_tcc/features/categories/repositories/category_repository_impl.dart';
import 'package:glorious_tcc/features/categories/services/category_service.dart';
import 'package:glorious_tcc/features/financial/controllers/financial_controller.dart';
import 'package:glorious_tcc/features/financial/repositories/financial_transaction_repository.dart';
import 'package:glorious_tcc/features/financial/repositories/financial_transaction_repository_impl.dart';
import 'package:glorious_tcc/features/financial/services/financial_transaction_service.dart';
import 'package:glorious_tcc/features/inventory/controllers/product_controller.dart';
import 'package:glorious_tcc/features/inventory/controllers/stock_movement_controller.dart';
import 'package:glorious_tcc/features/inventory/repositories/product_repository.dart';
import 'package:glorious_tcc/features/inventory/repositories/product_repository_impl.dart';
import 'package:glorious_tcc/features/inventory/repositories/stock_movement_repository.dart';
import 'package:glorious_tcc/features/inventory/repositories/stock_movement_repository_impl.dart';
import 'package:glorious_tcc/features/inventory/services/product_service.dart';
import 'package:glorious_tcc/features/inventory/services/stock_movement_service.dart';
import 'package:provider/provider.dart';
import 'package:provider/single_child_widget.dart';

class AppDependencies {
  static List<SingleChildWidget> get providers => [
        // Banco de dados
        Provider<SqfliteDatabase>(
          create: (_) => SqfliteDatabase.instance,
        ),

        // Cliente HTTP
        Provider<ApiClient>(
          create: (_) => ApiClient(
            baseUrl: AppConfig.apiBaseUrl,
          ),
        ),

        // Conectividade real com o servidor
        ChangeNotifierProvider<ConnectivityService>(
          create: (_) => ConnectivityService(
            baseUrl: AppConfig.apiBaseUrl,
          )..start(),
          lazy: false,
        ),

        // Repositórios
        Provider<UserRepository>(
          create: (context) => UserRepositoryImpl(
            database: context.read<SqfliteDatabase>(),
          ),
        ),

        Provider<CategoryRepository>(
          create: (context) => CategoryRepositoryImpl(
            database: context.read<SqfliteDatabase>(),
          ),
        ),

        Provider<FinancialTransactionRepository>(
          create: (context) => FinancialTransactionRepositoryImpl(
            database: context.read<SqfliteDatabase>(),
          ),
        ),

        Provider<ProductRepository>(
          create: (context) => ProductRepositoryImpl(
            database: context.read<SqfliteDatabase>(),
          ),
        ),

        Provider<StockMovementRepository>(
          create: (context) => StockMovementRepositoryImpl(
            database: context.read<SqfliteDatabase>(),
          ),
        ),

        Provider<AuthRepository>(
          create: (context) => AuthRepositoryImpl(
            apiClient: context.read<ApiClient>(),
          ),
        ),

        // Armazenamento seguro
        Provider<LocalAuthStorage>(
          create: (_) => LocalAuthStorageImpl(),
        ),

        Provider<TokenStorage>(
          create: (_) => TokenStorageImpl(),
        ),

        Provider<LastUserStorage>(
          create: (_) => LastUserStorageImpl(),
        ),

        // Segurança
        Provider<PasswordHasher>(
          create: (_) => PasswordHasher(),
        ),

        // Sessão
        ChangeNotifierProvider<SessionService>(
          create: (_) => SessionService(),
        ),

        // Serviços
        Provider<AuthService>(
          create: (context) => AuthService(
            authRepository: context.read<AuthRepository>(),
            userRepository: context.read<UserRepository>(),
            localAuthStorage: context.read<LocalAuthStorage>(),
            passwordHasher: context.read<PasswordHasher>(),
            tokenStorage: context.read<TokenStorage>(),
            lastUserStorage: context.read<LastUserStorage>(),
            sessionService: context.read<SessionService>(),
          ),
        ),

        // Armazenamento do cursor de sincronização
        Provider<SyncCursorStorage>(
          create: (context) => SyncCursorStorageImpl(
            database: context.read<SqfliteDatabase>(),
          ),
        ),

// Repositório de sincronização
        Provider<SyncRepository>(
          create: (context) => SyncRepositoryImpl(
            apiClient: context.read<ApiClient>(),
            tokenStorage: context.read<TokenStorage>(),
          ),
        ),

// Serviço de sincronização
        Provider<SyncService>(
          create: (context) => SyncService(
            syncRepository: context.read<SyncRepository>(),
            categoryRepository: context.read<CategoryRepository>(),
            transactionRepository:
                context.read<FinancialTransactionRepository>(),
            productRepository: context.read<ProductRepository>(),
            stockMovementRepository: context.read<StockMovementRepository>(),
            sessionService: context.read<SessionService>(),
            cursorStorage: context.read<SyncCursorStorage>(),
          ),
        ),

        ChangeNotifierProvider<AuthController>(
          create: (context) => AuthController(
            authService: context.read<AuthService>(),
            sessionService: context.read<SessionService>(),
            syncService: context.read<SyncService>(),
          ),
        ),

        Provider<CategoryService>(
          create: (context) => CategoryService(
            repository: context.read<CategoryRepository>(),
            sessionService: context.read<SessionService>(),
          ),
        ),

        ChangeNotifierProvider<CategoryController>(
          create: (context) => CategoryController(
            service: context.read<CategoryService>(),
          ),
        ),

        Provider<FinancialTransactionService>(
          create: (context) => FinancialTransactionService(
            transactionRepository:
                context.read<FinancialTransactionRepository>(),
            categoryRepository: context.read<CategoryRepository>(),
            sessionService: context.read<SessionService>(),
          ),
        ),

        ChangeNotifierProvider<FinancialController>(
          create: (context) => FinancialController(
            service: context.read<FinancialTransactionService>(),
          ),
        ),

        Provider<ProductService>(
          create: (context) => ProductService(
            repository: context.read<ProductRepository>(),
            sessionService: context.read<SessionService>(),
          ),
        ),

        ChangeNotifierProvider<ProductController>(
          create: (context) => ProductController(
            service: context.read<ProductService>(),
          ),
        ),

        Provider<StockMovementService>(
          create: (context) => StockMovementService(
            movementRepository: context.read<StockMovementRepository>(),
            productRepository: context.read<ProductRepository>(),
            sessionService: context.read<SessionService>(),
          ),
        ),

        ChangeNotifierProvider<StockMovementController>(
          create: (context) => StockMovementController(
            service: context.read<StockMovementService>(),
          ),
        ),

        // Inicialização da aplicação
        ChangeNotifierProvider<AppStartupService>(
          create: (context) => AppStartupService(
            authService: context.read<AuthService>(),
          )..initialize(),
        ),

        Provider<SyncCursorStorage>(
          create: (context) => SyncCursorStorageImpl(
            database: context.read<SqfliteDatabase>(),
          ),
        ),
        Provider<SyncService>(
          create: (context) => SyncService(
            syncRepository: SyncRepositoryImpl(
              apiClient: context.read<ApiClient>(),
              tokenStorage: context.read<TokenStorage>(),
            ),
            categoryRepository: context.read<CategoryRepository>(),
            transactionRepository:
                context.read<FinancialTransactionRepository>(),
            productRepository: context.read<ProductRepository>(),
            stockMovementRepository: context.read<StockMovementRepository>(),
            sessionService: context.read<SessionService>(),
            cursorStorage: context.read<SyncCursorStorage>(),
          ),
        ),
      ];
}
