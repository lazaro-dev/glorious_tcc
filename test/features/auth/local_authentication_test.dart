import 'package:flutter_test/flutter_test.dart';
import 'package:glorious_tcc/core/services/session_service.dart';
import 'package:glorious_tcc/data/database/sqflite_database.dart';
import 'package:glorious_tcc/features/auth/entities/auth_session.dart';
import 'package:glorious_tcc/features/auth/entities/local_password_credential.dart';
import 'package:glorious_tcc/features/auth/entities/user.dart';
import 'package:glorious_tcc/features/auth/exceptions/auth_exceptions.dart';
import 'package:glorious_tcc/features/auth/repositories/auth_repository.dart';
import 'package:glorious_tcc/features/auth/repositories/user_repository_impl.dart';
import 'package:glorious_tcc/features/auth/services/auth_service.dart';
import 'package:glorious_tcc/features/auth/services/last_user_storage.dart';
import 'package:glorious_tcc/features/auth/services/local_auth_storage.dart';
import 'package:glorious_tcc/features/auth/services/password_hasher.dart';
import 'package:glorious_tcc/features/auth/services/token_storage.dart';

import '../../support/app_test_harness.dart';

// Testes automatizados do aplicativo (TA01–TA03): autenticação com a
// credencial local, utilizada quando o servidor não está acessível.

/// API de autenticação simulada: aceita o login ou falha por falta de rede.
class FakeAuthRepository implements AuthRepository {
  bool serverReachable = true;

  final User user = User(
    uuid: 'b6f1c0de-0000-4000-8000-0000000000aa',
    name: 'Agricultora',
    email: 'agricultora@teste.com',
    createdAt: DateTime.utc(2026, 12, 1),
  );

  @override
  Future<AuthSession> login({
    required String email,
    required String password,
  }) async {
    if (!serverReachable) {
      throw const NetworkException('Sem conexão com a internet.');
    }

    if (email != user.email || password != 'senha123') {
      throw const InvalidCredentialsException('E-mail ou senha inválidos.');
    }

    return AuthSession(user: user, accessToken: 'token-jwt');
  }

  @override
  Future<AuthSession> register({
    required String name,
    required String email,
    required String password,
  }) {
    throw UnimplementedError();
  }
}

class InMemoryLocalAuthStorage implements LocalAuthStorage {
  final Map<String, LocalPasswordCredential> credentials = {};

  @override
  Future<void> saveCredential({
    required String userUuid,
    required LocalPasswordCredential credential,
  }) async {
    credentials[userUuid] = credential;
  }

  @override
  Future<LocalPasswordCredential?> findCredential(String userUuid) async {
    return credentials[userUuid];
  }

  @override
  Future<void> deleteCredential(String userUuid) async {
    credentials.remove(userUuid);
  }
}

class InMemoryTokenStorage implements TokenStorage {
  String? token;

  @override
  Future<void> save(String token) async => this.token = token;

  @override
  Future<String?> read() async => token;

  @override
  Future<void> delete() async => token = null;
}

class InMemoryLastUserStorage implements LastUserStorage {
  String? userUuid;

  @override
  Future<void> save(String userUuid) async => this.userUuid = userUuid;

  @override
  Future<String?> read() async => userUuid;

  @override
  Future<void> delete() async => userUuid = null;
}

void main() {
  group('TA01 – Credencial local para o login offline', () {
    test('aceita a senha correta, recusa a incorreta e não guarda a senha',
        () async {
      final hasher = PasswordHasher();

      final credential = await hasher.createCredential('senha123');

      expect(credential.algorithm, 'pbkdf2-hmac-sha256');
      expect(credential.verifier, isNot(contains('senha123')));
      expect(
        await hasher.verifyPassword(
          password: 'senha123',
          credential: credential,
        ),
        isTrue,
      );
      expect(
        await hasher.verifyPassword(
          password: 'senha124',
          credential: credential,
        ),
        isFalse,
      );

      // Cada credencial usa um salt aleatório: a mesma senha gera
      // verificadores diferentes.
      final other = await hasher.createCredential('senha123');
      expect(other.salt, isNot(credential.salt));
      expect(other.verifier, isNot(credential.verifier));
    });
  });

  group('Login sem conexão com o servidor', () {
    late SqfliteDatabase database;
    late FakeAuthRepository api;
    late InMemoryLocalAuthStorage localAuth;
    late InMemoryTokenStorage tokens;
    late SessionService session;
    late AuthService auth;

    setUp(() async {
      database = await openTestDatabase();
      api = FakeAuthRepository();
      localAuth = InMemoryLocalAuthStorage();
      tokens = InMemoryTokenStorage();
      session = SessionService();

      auth = AuthService(
        authRepository: api,
        userRepository: UserRepositoryImpl(database: database),
        localAuthStorage: localAuth,
        passwordHasher: PasswordHasher(),
        tokenStorage: tokens,
        sessionService: session,
        lastUserStorage: InMemoryLastUserStorage(),
      );
    });

    tearDown(() async => (await database.database).close());

    test(
        'TA02 – após um login online no dispositivo, a mesma conta entra '
        'sem conexão com a credencial local', () async {
      await auth.login(email: 'agricultora@teste.com', password: 'senha123');

      expect(session.isOnline, isTrue);
      expect(tokens.token, 'token-jwt');
      expect(localAuth.credentials, contains(api.user.uuid));

      await auth.logout();
      api.serverReachable = false;

      await expectLater(
        auth.login(email: 'agricultora@teste.com', password: 'senha999'),
        throwsA(isA<InvalidCredentialsException>()),
      );

      final user = await auth.login(
        email: 'agricultora@teste.com',
        password: 'senha123',
      );

      expect(user.uuid, api.user.uuid);
      expect(session.isOffline, isTrue);
      // A sessão offline não tem token: a sincronização exige novo login
      // online.
      expect(session.accessToken, isNull);
    });

    test(
        'TA03 – uma conta que nunca entrou online no dispositivo não '
        'entra sem conexão', () async {
      api.serverReachable = false;

      await expectLater(
        auth.login(email: 'agricultora@teste.com', password: 'senha123'),
        throwsA(isA<OfflineAuthenticationUnavailableException>()),
      );

      expect(session.isAuthenticated, isFalse);
    });
  });
}
