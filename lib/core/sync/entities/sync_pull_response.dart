import 'sync_remote_change.dart';

class SyncPullResponse {
  final bool success;
  final List<SyncRemoteChange> changes;
  final String? nextCursor;
  final bool hasMore;

  const SyncPullResponse({
    required this.success,
    required this.changes,
    required this.nextCursor,
    required this.hasMore,
  });

  factory SyncPullResponse.fromJson(Map<String, dynamic> json) {
    final pagination = Map<String, dynamic>.from(
      json['pagination'] as Map,
    );

    return SyncPullResponse(
      success: json['success'] as bool,
      changes: (json['changes'] as List)
          .map(
            (item) => SyncRemoteChange.fromJson(
              Map<String, dynamic>.from(item as Map),
            ),
          )
          .toList(),
      nextCursor: pagination['nextCursor'] as String?,
      hasMore: pagination['hasMore'] as bool,
    );
  }
}