class SyncResult {
  final String entity;
  final String uuid;
  final String status;
  final DateTime? updatedAt;
  final DateTime? synchronizedAt;
  final Map<String, dynamic>? serverVersion;
  final String? message;

  const SyncResult({
    required this.entity,
    required this.uuid,
    required this.status,
    this.updatedAt,
    this.synchronizedAt,
    this.serverVersion,
    this.message,
  });

  bool get isSynced => status == 'synced';

  bool get isConflict => status == 'conflict';

  bool get isRejected => status == 'rejected';

  factory SyncResult.fromJson(Map<String, dynamic> json) {
    return SyncResult(
      entity: json['entity'] as String,
      uuid: json['uuid'] as String,
      status: json['status'] as String,
      updatedAt: json['updatedAt'] != null
          ? DateTime.parse(json['updatedAt'] as String)
          : null,
      synchronizedAt: json['synchronizedAt'] != null
          ? DateTime.parse(json['synchronizedAt'] as String)
          : null,
      serverVersion: json['serverVersion'] != null
          ? Map<String, dynamic>.from(json['serverVersion'] as Map)
          : null,
      message: json['message'] as String?,
    );
  }
}
