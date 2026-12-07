import 'package:glorious_tcc/core/services/session_service.dart';
import 'package:glorious_tcc/features/auth/entities/auth_session.dart';
import 'package:glorious_tcc/features/auth/entities/user.dart';
import 'package:glorious_tcc/features/auth/exceptions/auth_exceptions.dart';
import 'package:glorious_tcc/features/auth/repositories/auth_repository.dart';
import 'package:glorious_tcc/features/auth/repositories/user_repository.dart';
import 'package:glorious_tcc/features/auth/services/last_user_storage.dart';
import 'package:glorious_tcc/features/auth/services/local_auth_storage.dart';
import 'package:glorious_tcc/features/auth/services/password_hasher.dart';
import 'package:glorious_tcc/features/auth/services/token_storage.dart';

class AuthService {
  final AuthRepository _authRepository;
  final UserRepository _userRepository;
  final LocalAuthStorage _localAuthStorage;
  final PasswordHasher _passwordHasher;
  final TokenStorage _tokenStorage;
  final SessionService _sessionService;
  final LastUserStorage _lastUserStorage;

  AuthService({
    required AuthRepository authRepository,
    required UserRepository userRepository,
    required LocalAuthStorage localAuthStorage,
    required PasswordHasher passwordHasher,
    required TokenStorage tokenStorage,
    required SessionService sessionService,
    required LastUserStorage lastUserStorage,
  })  : _authRepository = authRepository,
        _userRepository = userRepository,
        _localAuthStorage = localAuthStorage,
        _passwordHasher = passwordHasher,
        _tokenStorage = tokenStorage,
        _sessionService = sessionService,
        _lastUserStorage = lastUserStorage;

  Future<User> register({
    required String name,
    required String email,
    required String password,
  }) async {
    _validateRegistration(
      name: name,
      email: email,
      password: password,
    );

    final authSession = await _authRepository.register(
      name: name.trim(),
      email: email.trim(),
      password: password,
    );

    await _persistAuthentication(
      authSession: authSession,
      password: password,
    );

    return authSession.user;
  }

  Future<User> login({
    required String email,
    required String password,
  }) async {
    _validateLogin(
      email: email,
      password: password,
    );

    final normalizedEmail = email.trim();

    try {
      final authSession = await _authRepository.login(
        email: normalizedEmail,
        password: password,
      );

      await _persistAuthentication(
        authSession: authSession,
        password: password,
      );

      return authSession.user;
    } on NetworkException {
      return _loginOffline(
        email: normalizedEmail,
        password: password,
      );
    }
  }

  Future<void> logout() async {
    try {
      await Future.wait([
        _tokenStorage.delete(),
        _lastUserStorage.delete(),
      ]);
    } finally {
      _sessionService.endSession();
    }
  }

  Future<bool> restoreSession() async {
    final userUuid = await _lastUserStorage.read();

    if (userUuid == null || userUuid.isEmpty) {
      return false;
    }

    final user = await _userRepository.findByUuid(userUuid);

    if (user == null) {
      await _lastUserStorage.delete();
      await _tokenStorage.delete();
      return false;
    }

    final accessToken = await _tokenStorage.read();

    if (accessToken != null && accessToken.isNotEmpty) {
      _sessionService.startOnlineSession(
        AuthSession(
          user: user,
          accessToken: accessToken,
        ),
      );
    } else {
      _sessionService.startOfflineSession(user);
    }

    return true;
  }

  Future<User> _loginOffline({
    required String email,
    required String password,
  }) async {
    final user = await _userRepository.findByEmail(email);

    if (user == null) {
      throw const OfflineAuthenticationUnavailableException(
        'Não existe uma conta local disponível para este usuário.',
      );
    }

    final credential = await _localAuthStorage.findCredential(user.uuid);

    if (credential == null) {
      throw const OfflineAuthenticationUnavailableException(
        'Não existem credenciais locais para autenticação offline.',
      );
    }

    final isValid = await _passwordHasher.verifyPassword(
      password: password,
      credential: credential,
    );

    if (!isValid) {
      throw const InvalidCredentialsException(
        'E-mail ou senha inválidos.',
      );
    }

    await _lastUserStorage.save(user.uuid);

    _sessionService.startOfflineSession(user);

    return user;
  }

  void _validateLogin({
    required String email,
    required String password,
  }) {
    if (email.trim().isEmpty) {
      throw ArgumentError('Informe o e-mail.');
    }

    if (password.isEmpty) {
      throw ArgumentError('Informe a senha.');
    }
  }

  Future<void> _persistAuthentication({
    required AuthSession authSession,
    required String password,
  }) async {
    final credential = await _passwordHasher.createCredential(password);

    await _userRepository.save(authSession.user);

    await _localAuthStorage.saveCredential(
      userUuid: authSession.user.uuid,
      credential: credential,
    );

    await _tokenStorage.save(authSession.accessToken);

    await _lastUserStorage.save(authSession.user.uuid);

    _sessionService.startOnlineSession(authSession);
  }

  void _validateRegistration({
    required String name,
    required String email,
    required String password,
  }) {
    if (name.trim().isEmpty) {
      throw ArgumentError('Informe o nome.');
    }

    if (email.trim().isEmpty) {
      throw ArgumentError('Informe o e-mail.');
    }

    if (password.isEmpty) {
      throw ArgumentError('Informe a senha.');
    }
  }
}
