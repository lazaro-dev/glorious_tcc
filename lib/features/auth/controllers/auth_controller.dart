
import 'package:flutter/foundation.dart';
import 'package:glorious_tcc/core/services/session_service.dart';
import 'package:glorious_tcc/core/sync/services/sync_service.dart';
import 'package:glorious_tcc/features/auth/services/auth_service.dart';
import 'package:glorious_tcc/core/errors/error_message.dart';

enum AuthStatus {
  initial,
  loading,
  success,
  error,
}

class AuthController extends ChangeNotifier {
  final AuthService _authService;
  final SyncService _syncService;
  final SessionService _sessionService;

  AuthStatus _status = AuthStatus.initial;
  String? _errorMessage;
  String? _syncErrorMessage;

  AuthController({
    required AuthService authService,
    required SyncService syncService,
    required SessionService sessionService,
  })  : _authService = authService,
        _syncService = syncService,
        _sessionService = sessionService;

  AuthStatus get status => _status;
  String? get errorMessage => _errorMessage;
  String? get syncErrorMessage => _syncErrorMessage;

  bool get isLoading => _status == AuthStatus.loading;

  Future<bool> login({
    required String email,
    required String password,
  }) async {
    if (isLoading) return false;

    _setLoading();

    try {
      await _authService.login(
        email: email.trim(),
        password: password,
      );

      // Sincroniza somente quando a autenticação foi online.
      if (_sessionService.isOnline) {
        try {
          await _syncService.synchronize();
        } catch (error) {
          // A falha de sincronização não invalida o login.
          _syncErrorMessage = readableError(error);
        }
      }

      _status = AuthStatus.success;
      notifyListeners();

      return true;
    } catch (error) {
      _setError(error);
      return false;
    }
  }

  Future<bool> register({
    required String name,
    required String email,
    required String password,
  }) async {
    if (isLoading) return false;

    _setLoading();

    try {
      await _authService.register(
        name: name.trim(),
        email: email.trim(),
        password: password,
      );

      _status = AuthStatus.success;
      notifyListeners();

      return true;
    } catch (error) {
      _setError(error);
      return false;
    }
  }

  Future<void> logout() async {
    if (isLoading) return;

    _setLoading();

    try {
      await _authService.logout();

      _status = AuthStatus.initial;
      _errorMessage = null;
      _syncErrorMessage = null;
    } catch (error) {
      _setError(error);
    }

    notifyListeners();
  }

  void reset() {
    _status = AuthStatus.initial;
    _errorMessage = null;
    _syncErrorMessage = null;
    notifyListeners();
  }

  void _setLoading() {
    _status = AuthStatus.loading;
    _errorMessage = null;
    _syncErrorMessage = null;
    notifyListeners();
  }

  void _setError(Object error) {
    _status = AuthStatus.error;
    _errorMessage = readableError(error);
    notifyListeners();
  }
}
