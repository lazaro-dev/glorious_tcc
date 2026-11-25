import 'package:flutter/foundation.dart';
import 'package:glorious_tcc/features/auth/services/auth_service.dart';

enum AppStartupStatus {
  initializing,
  authenticated,
  unauthenticated,
  error,
}

class AppStartupService extends ChangeNotifier {
  final AuthService _authService;

  AppStartupStatus _status = AppStartupStatus.initializing;
  Future<void>? _initialization;

  AppStartupService({
    required AuthService authService,
  }) : _authService = authService;

  AppStartupStatus get status => _status;

  bool get isInitializing => _status == AppStartupStatus.initializing;

  Future<void> initialize() {
    return _initialization ??= _runInitialization();
  }

  Future<void> _runInitialization() async {
    _status = AppStartupStatus.initializing;
    notifyListeners();

    debugPrint('[STARTUP] Iniciando inicialização');

    try {
      debugPrint('[STARTUP] Restaurando sessão...');

      final hasSession = await _authService.restoreSession();

      debugPrint('[STARTUP] Sessão restaurada: $hasSession');

      _status = hasSession
          ? AppStartupStatus.authenticated
          : AppStartupStatus.unauthenticated;
    } catch (error, stackTrace) {
      debugPrint('[STARTUP] Erro: $error');
      debugPrintStack(stackTrace: stackTrace);

      _status = AppStartupStatus.error;
    }

    debugPrint('[STARTUP] Estado final: $_status');

    notifyListeners();
  }
  // Future<void> _runInitialization() async {
  //   _status = AppStartupStatus.initializing;
  //   notifyListeners();

  //   try {
  //     final hasSession = await _authService.restoreSession();

  //     _status = hasSession
  //         ? AppStartupStatus.authenticated
  //         : AppStartupStatus.unauthenticated;
  //   } catch (_) {
  //     _status = AppStartupStatus.error;
  //   }

  //   notifyListeners();
  // }

  Future<void> retry() async {
    _initialization = null;
    await initialize();
  }
}
