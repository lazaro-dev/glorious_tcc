class SyncResult {
  final String entity;
  final String uuid;
  final String status;
  final DateTime? synchronizedAt;
  final Map<String, dynamic>? serverData;
  final String? reason;
  final String? message;

  const SyncResult({
    required this.entity,
    required this.uuid,
    required this.status,
    this.synchronizedAt,
    this.serverData,
    this.reason,
    this.message,
  });

  bool get isSynced => status == 'synced';

  bool get isConflict => status == 'conflict';

  bool get isRejected => status == 'rejected';

  bool get shouldRetry => reason == 'insufficient_stock';

  factory SyncResult.fromJson(Map<String, dynamic> json) {
    return SyncResult(
      entity: json['entity'] as String,
      uuid: json['uuid'] as String,
      status: json['status'] as String,
      synchronizedAt: json['synchronizedAt'] != null
          ? DateTime.parse(json['synchronizedAt'] as String)
          : null,
      serverData: json['serverData'] != null
          ? Map<String, dynamic>.from(json['serverData'] as Map)
          : null,
      reason: json['reason'] as String?,
      message: json['message'] as String?,
    );
  }
}
