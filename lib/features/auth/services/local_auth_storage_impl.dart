import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:glorious_tcc/features/auth/entities/local_password_credential.dart';
import 'package:glorious_tcc/features/auth/services/local_auth_storage.dart';

class LocalAuthStorageImpl implements LocalAuthStorage {
  static const String _credentialKeyPrefix = 'auth.credentials.';

  final FlutterSecureStorage _storage;

  LocalAuthStorageImpl({
    FlutterSecureStorage? storage,
  }) : _storage = storage ?? const FlutterSecureStorage();

  String _credentialKey(String userUuid) {
    return '$_credentialKeyPrefix$userUuid';
  }

  @override
  Future<void> saveCredential({
    required String userUuid,
    required LocalPasswordCredential credential,
  }) async {
    await _storage.write(
      key: _credentialKey(userUuid),
      value: jsonEncode(credential.toMap()),
    );
  }

  @override
  Future<LocalPasswordCredential?> findCredential(
    String userUuid,
  ) async {
    final value = await _storage.read(
      key: _credentialKey(userUuid),
    );

    if (value == null) return null;

    final map = jsonDecode(value) as Map<String, dynamic>;

    return LocalPasswordCredential.fromMap(map);
  }

  @override
  Future<void> deleteCredential(String userUuid) async {
    await _storage.delete(
      key: _credentialKey(userUuid),
    );
  }
}