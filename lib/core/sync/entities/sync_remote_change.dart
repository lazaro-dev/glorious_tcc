class SyncRemoteChange {
  final String entity;
  final String uuid;
  final Map<String, dynamic> data;

  const SyncRemoteChange({
    required this.entity,
    required this.uuid,
    required this.data,
  });

  factory SyncRemoteChange.fromJson(Map<String, dynamic> json) {
    return SyncRemoteChange(
      entity: json['entity'] as String,
      uuid: json['uuid'] as String,
      data: Map<String, dynamic>.from(json['data'] as Map),
    );
  }
}