import 'package:glorious_tcc/core/enums/stock_movement_type.dart';
import 'package:glorious_tcc/core/enums/sync_status.dart';

class StockMovement {
  final String uuid;
  final String productUuid;
  final StockMovementType type;
  final double quantity;
  final String? description;
  final DateTime date;
  final String userUuid;

  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? deletedAt;

  final SyncStatus syncStatus;
  final DateTime? synchronizedAt;
  final String? syncMessage;

  const StockMovement(
      {required this.uuid,
      required this.productUuid,
      required this.type,
      required this.quantity,
      this.description,
      required this.date,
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
