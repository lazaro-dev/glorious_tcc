import 'package:glorious_tcc/core/enums/transaction_type.dart';
import 'package:glorious_tcc/features/financial/entities/financial_transaction.dart';

abstract class FinancialTransactionRepository {
  Future<void> create(FinancialTransaction transaction);

  Future<void> update(FinancialTransaction transaction);

  Future<void> softDelete({
    required String uuid,
    required String userUuid,
    required DateTime deletedAt,
  });

  Future<FinancialTransaction?> findByUuid({
    required String uuid,
    required String userUuid,
  });

  Future<List<FinancialTransaction>> findAll({
    required String userUuid,
    TransactionType? type,
    String? categoryUuid,
    DateTime? startDate,
    DateTime? endDate,
    bool includeDeleted = false,
  });

  Future<List<FinancialTransaction>> findPending(String userUuid);

  Future<void> markAsSynced({
    required String uuid,
    required String userUuid,
    required DateTime expectedUpdatedAt,
    required DateTime synchronizedAt,
  });

  Future<void> markAsRejected({
    required String uuid,
    required String userUuid,
    required DateTime expectedUpdatedAt,
    required String? message,
  });

  Future<void> upsertFromRemote(
    FinancialTransaction transaction,
  );
}
