abstract class SyncCursorStorage {
  Future<String?> read(String userUuid);

  Future<void> save({
    required String userUuid,
    required String cursor,
  });

  Future<void> delete(String userUuid);
}