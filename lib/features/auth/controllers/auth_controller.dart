import 'package:flutter/foundation.dart';
import 'package:glorious_tcc/features/auth/services/auth_service.dart';

enum AuthStatus {
  initial,
  loading,
  success,
  error,
}

class AuthController extends ChangeNotifier {
  final AuthService _authService;

  AuthStatus _status = AuthStatus.initial;
  String? _errorMessage;

  AuthController({
    required AuthService authService,
  }) : _authService = authService;

  AuthStatus get status => _status;
  String? get errorMessage => _errorMessage;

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
    } catch (error) {
      _setError(error);
    }

    notifyListeners();
  }

  void reset() {
    _status = AuthStatus.initial;
    _errorMessage = null;
    notifyListeners();
  }

  void _setLoading() {
    _status = AuthStatus.loading;
    _errorMessage = null;
    notifyListeners();
  }

  void _setError(Object error) {
    _status = AuthStatus.error;
    _errorMessage = error.toString();
    notifyListeners();
  }
}
