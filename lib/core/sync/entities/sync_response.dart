import 'sync_result.dart';

class SyncResponse {
  final bool success;
  final List<SyncResult> results;

  const SyncResponse({
    required this.success,
    required this.results,
  });

  factory SyncResponse.fromJson(Map<String, dynamic> json) {
    return SyncResponse(
      success: json['success'] as bool,
      results: (json['results'] as List)
          .map(
            (item) => SyncResult.fromJson(
              Map<String, dynamic>.from(item as Map),
            ),
          )
          .toList(),
    );
  }
}
