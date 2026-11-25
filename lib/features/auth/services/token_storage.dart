abstract class TokenStorage {
  Future<void> save(String token);

  Future<String?> read();

  Future<void> delete();
}