
import 'package:glorious_tcc/features/auth/entities/auth_session.dart';
import 'package:glorious_tcc/features/auth/entities/user.dart';
import 'package:glorious_tcc/features/auth/repositories/auth_repository.dart';
import 'package:uuid/uuid.dart';


class FakeAuthRepository implements AuthRepository {
  @override
  Future<AuthSession> login({
    required String email,
    required String password,
  }) async {
    return AuthSession(
      user: User(
        uuid: const Uuid().v4(),
        name: 'Usuário Teste',
        email: email.trim().toLowerCase(),
        createdAt: DateTime.now().toUtc(),
      ),
      accessToken: 'fake-token',
    );
  }

  @override
  Future<AuthSession> register({
    required String name,
    required String email,
    required String password,
  }) async {
    return AuthSession(
      user: User(
        uuid: const Uuid().v4(),
        name: name.trim(),
        email: email.trim().toLowerCase(),
        createdAt: DateTime.now().toUtc(),
      ),
      accessToken: 'fake-token',
    );
  }
}
