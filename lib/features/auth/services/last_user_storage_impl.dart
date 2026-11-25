import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:glorious_tcc/features/auth/services/last_user_storage.dart';


class LastUserStorageImpl implements LastUserStorage {
  static const String _lastUserKey = 'auth.last_user_uuid';

  final FlutterSecureStorage _storage;

  LastUserStorageImpl({
    FlutterSecureStorage? storage,
  }) : _storage = storage ?? const FlutterSecureStorage();

  @override
  Future<void> save(String userUuid) async {
    await _storage.write(
      key: _lastUserKey,
      value: userUuid,
    );
  }

  @override
  Future<String?> read() {
    return _storage.read(key: _lastUserKey);
  }

  @override
  Future<void> delete() async {
    await _storage.delete(key: _lastUserKey);
  }
}