import 'package:glorious_tcc/core/enums/sync_status.dart';
import 'package:glorious_tcc/core/enums/transaction_type.dart';

class Category {
  final String uuid;
  final String name;
  final TransactionType type;
  final String userUuid;

  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? deletedAt;

  final SyncStatus syncStatus;
  final DateTime? synchronizedAt;
  final String? syncMessage;

  const Category({
    required this.uuid,
    required this.name,
    required this.type,
    required this.userUuid,
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
    this.syncStatus = SyncStatus.pending,
    this.synchronizedAt,
    this.syncMessage
  });

  bool get isDeleted => deletedAt != null;

  bool get isPending => syncStatus == SyncStatus.pending;
}