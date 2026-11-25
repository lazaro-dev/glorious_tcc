import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:glorious_tcc/features/auth/services/token_storage.dart';


class TokenStorageImpl implements TokenStorage {
  static const String _tokenKey = 'auth.access_token';

  final FlutterSecureStorage _storage;

  TokenStorageImpl({
    FlutterSecureStorage? storage,
  }) : _storage = storage ?? const FlutterSecureStorage();

  @override
  Future<void> save(String token) async {
    await _storage.write(
      key: _tokenKey,
      value: token,
    );
  }

  @override
  Future<String?> read() {
    return _storage.read(key: _tokenKey);
  }

  @override
  Future<void> delete() async {
    await _storage.delete(key: _tokenKey);
  }
}