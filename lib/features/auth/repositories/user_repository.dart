
import 'package:glorious_tcc/features/auth/entities/user.dart';

abstract class UserRepository {
  Future<void> save(User user);

  Future<User?> findByUuid(String uuid);

  Future<User?> findByEmail(String email);

  Future<List<User>> findAll();

  Future<void> delete(String uuid);
}