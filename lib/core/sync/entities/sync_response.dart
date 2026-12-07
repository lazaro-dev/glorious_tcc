
import 'sync_result.dart';

class SyncResponse {
  final List<SyncResult> results;

  const SyncResponse({
    required this.results,
  });

  factory SyncResponse.fromJson(Map<String, dynamic> json) {
    return SyncResponse(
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
