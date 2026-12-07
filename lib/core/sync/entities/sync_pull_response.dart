import 'sync_remote_change.dart';

class SyncPullResponse {
  final List<SyncRemoteChange> changes;
  final int nextCursor;
  final bool hasMore;

  const SyncPullResponse({
    required this.changes,
    required this.nextCursor,
    required this.hasMore,
  });

  factory SyncPullResponse.fromJson(Map<String, dynamic> json) {
    return SyncPullResponse(
      changes: (json['changes'] as List)
          .map(
            (item) => SyncRemoteChange.fromJson(
              Map<String, dynamic>.from(item as Map),
            ),
          )
          .toList(),
      nextCursor: json['nextCursor'] as int,
      hasMore: json['hasMore'] as bool,
    );
  }
}
