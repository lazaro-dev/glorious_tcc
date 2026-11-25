class SyncChange {
  final String entity;
  final String operation;
  final String uuid;
  final DateTime updatedAt;
  final Map<String, dynamic> data;

  const SyncChange({
    required this.entity,
    required this.operation,
    required this.uuid,
    required this.updatedAt,
    required this.data,
  });

  Map<String, dynamic> toJson() {
    return {
      'entity': entity,
      'operation': operation,
      'uuid': uuid,
      'updatedAt': updatedAt.toUtc().toIso8601String(),
      'data': data,
    };
  }
}