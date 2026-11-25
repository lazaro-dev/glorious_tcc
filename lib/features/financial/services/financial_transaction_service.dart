
import 'package:glorious_tcc/core/enums/sync_status.dart';
import 'package:glorious_tcc/core/enums/transaction_type.dart';
import 'package:glorious_tcc/core/services/session_service.dart';
import 'package:glorious_tcc/features/categories/repositories/category_repository.dart';
import 'package:glorious_tcc/features/financial/entities/financial_transaction.dart';
import 'package:glorious_tcc/features/financial/repositories/financial_transaction_repository.dart';
import 'package:uuid/uuid.dart';

class FinancialTransactionService {
  final FinancialTransactionRepository _transactionRepository;
  final CategoryRepository _categoryRepository;
  final SessionService _sessionService;

  final Uuid _uuid = const Uuid();

  FinancialTransactionService({
    required FinancialTransactionRepository transactionRepository,
    required CategoryRepository categoryRepository,
    required SessionService sessionService,
  })  : _transactionRepository = transactionRepository,
        _categoryRepository = categoryRepository,
        _sessionService = sessionService;

  Future<FinancialTransaction> create({
    String? description,
    required int amount,
    required DateTime date,
    required TransactionType type,
    required String categoryUuid,
  }) async {
    if (amount <= 0) {
      throw ArgumentError('O valor deve ser maior que zero.');
    }

    final userUuid = _sessionService.requireCurrentUserUuid;

    await _validateCategory(
      categoryUuid: categoryUuid,
      userUuid: userUuid,
      type: type,
    );

    final now = DateTime.now().toUtc();

    final transaction = FinancialTransaction(
      uuid: _uuid.v4(),
      description: _normalizeDescription(description),
      amount: amount,
      date: date.toUtc(),
      type: type,
      categoryUuid: categoryUuid,
      userUuid: userUuid,
      createdAt: now,
      updatedAt: now,
    );

    await _transactionRepository.create(transaction);

    return transaction;
  }

  Future<FinancialTransaction> update({
    required String uuid,
    String? description,
    required int amount,
    required DateTime date,
    required TransactionType type,
    required String categoryUuid,
  }) async {
    if (amount <= 0) {
      throw ArgumentError('O valor deve ser maior que zero.');
    }

    final userUuid = _sessionService.requireCurrentUserUuid;

    final existing = await _transactionRepository.findByUuid(
      uuid: uuid,
      userUuid: userUuid,
    );

    if (existing == null || existing.isDeleted) {
      throw StateError('Movimentação financeira não encontrada.');
    }

    await _validateCategory(
      categoryUuid: categoryUuid,
      userUuid: userUuid,
      type: type,
    );

    final updated = FinancialTransaction(
      uuid: existing.uuid,
      description: _normalizeDescription(description),
      amount: amount,
      date: date.toUtc(),
      type: type,
      categoryUuid: categoryUuid,
      userUuid: existing.userUuid,
      createdAt: existing.createdAt,
      updatedAt: DateTime.now().toUtc(),
      syncStatus: SyncStatus.pending,
      synchronizedAt: null,
    );

    await _transactionRepository.update(updated);

    return updated;
  }

  Future<void> delete(String uuid) async {
    final userUuid = _sessionService.requireCurrentUserUuid;

    final transaction = await _transactionRepository.findByUuid(
      uuid: uuid,
      userUuid: userUuid,
    );

    if (transaction == null || transaction.isDeleted) {
      throw StateError('Movimentação financeira não encontrada.');
    }

    await _transactionRepository.softDelete(
      uuid: uuid,
      userUuid: userUuid,
      deletedAt: DateTime.now().toUtc(),
    );
  }

  Future<FinancialTransaction?> findByUuid(String uuid) async {
    final userUuid = _sessionService.requireCurrentUserUuid;

    final transaction = await _transactionRepository.findByUuid(
      uuid: uuid,
      userUuid: userUuid,
    );

    if (transaction == null || transaction.isDeleted) {
      return null;
    }

    return transaction;
  }

  Future<List<FinancialTransaction>> findAll({
    TransactionType? type,
    String? categoryUuid,
    DateTime? startDate,
    DateTime? endDate,
  }) async {
    final userUuid = _sessionService.requireCurrentUserUuid;

    if (startDate != null &&
        endDate != null &&
        startDate.isAfter(endDate)) {
      throw ArgumentError('A data inicial não pode ser posterior à data final.');
    }

    return _transactionRepository.findAll(
      userUuid: userUuid,
      type: type,
      categoryUuid: categoryUuid,
      startDate: startDate,
      endDate: endDate,
    );
  }

  Future<void> _validateCategory({
    required String categoryUuid,
    required String userUuid,
    required TransactionType type,
  }) async {
    final category = await _categoryRepository.findByUuid(
      uuid: categoryUuid,
      userUuid: userUuid,
    );

    if (category == null || category.isDeleted) {
      throw StateError('Categoria não encontrada ou indisponível.');
    }

    if (category.type != type) {
      throw ArgumentError(
        'O tipo da movimentação não corresponde ao tipo da categoria.',
      );
    }
  }

  String? _normalizeDescription(String? description) {
    final normalized = description?.trim();

    if (normalized == null || normalized.isEmpty) {
      return null;
    }

    return normalized;
  }
}
