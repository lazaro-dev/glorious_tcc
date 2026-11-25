import 'package:glorious_tcc/core/sync/entities/sync_change.dart';
import 'package:glorious_tcc/core/sync/entities/sync_pull_response.dart';
import 'package:glorious_tcc/core/sync/entities/sync_response.dart';

abstract class SyncRepository {
  Future<SyncResponse> push({
    required List<SyncChange> changes,
  });

  Future<SyncPullResponse> pull({
    String? cursor,
    int limit = 100,
  });
}