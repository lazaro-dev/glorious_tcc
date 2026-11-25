import '../entities/local_password_credential.dart';

abstract class LocalAuthStorage {
  Future<void> saveCredential({
    required String userUuid,
    required LocalPasswordCredential credential,
  });

  Future<LocalPasswordCredential?> findCredential(String userUuid);

  Future<void> deleteCredential(String userUuid);
}