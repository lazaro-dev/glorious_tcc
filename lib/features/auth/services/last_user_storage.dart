abstract class LastUserStorage {
  Future<void> save(String userUuid);

  Future<String?> read();

  Future<void> delete();
}