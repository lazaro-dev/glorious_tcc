import 'package:glorious_tcc/core/enums/sync_status.dart';

class Product {
  final String uuid;
  final String name;
  final String? description;
  final String unit;
  final String userUuid;

  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? deletedAt;

  final SyncStatus syncStatus;
  final DateTime? synchronizedAt;
  final String? syncMessage;

  const Product(
      {required this.uuid,
      required this.name,
      this.description,
      required this.unit,
      required this.userUuid,
      required this.createdAt,
      required this.updatedAt,
      this.deletedAt,
      this.syncStatus = SyncStatus.pending,
      this.synchronizedAt,
      this.syncMessage});

  bool get isDeleted => deletedAt != null;

  bool get isPending => syncStatus == SyncStatus.pending;
}
