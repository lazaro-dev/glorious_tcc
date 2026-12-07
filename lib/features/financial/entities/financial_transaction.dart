import 'package:glorious_tcc/core/enums/sync_status.dart';
import 'package:glorious_tcc/core/enums/transaction_type.dart';

class FinancialTransaction {
  final String uuid;
  final String? description;
  final int amount;
  final DateTime date;
  final TransactionType type;

  final String categoryUuid;
  final String userUuid;

  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? deletedAt;

  final SyncStatus syncStatus;
  final DateTime? synchronizedAt;
  final String? syncMessage;

  const FinancialTransaction(
      {required this.uuid,
      this.description,
      required this.amount,
      required this.date,
      required this.type,
      required this.categoryUuid,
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
