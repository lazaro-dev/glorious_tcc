
import 'package:flutter/foundation.dart';
import 'package:glorious_tcc/core/enums/transaction_type.dart';
import 'package:glorious_tcc/features/financial/entities/financial_transaction.dart';
import 'package:glorious_tcc/features/financial/services/financial_transaction_service.dart';
import 'package:glorious_tcc/core/errors/error_message.dart';

class FinancialController extends ChangeNotifier {
  final FinancialTransactionService _service;

  FinancialController({
    required FinancialTransactionService service,
  }) : _service = service;

  List<FinancialTransaction> _transactions = [];

  TransactionType? _selectedType;

  bool _isLoading = false;
  String? _errorMessage;

  List<FinancialTransaction> get transactions => _transactions;

  TransactionType? get selectedType => _selectedType;

  bool get isLoading => _isLoading;

  String? get errorMessage => _errorMessage;

  Future<void> loadTransactions() async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      _transactions = await _service.findAll(
        type: _selectedType,
      );
    } catch (error) {
      _errorMessage = readableError(error);
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> filterByType(TransactionType? type) async {
    if (_selectedType == type) return;

    _selectedType = type;

    await loadTransactions();
  }

  Future<FinancialTransaction> create({
    String? description,
    required int amount,
    required DateTime date,
    required TransactionType type,
    required String categoryUuid,
  }) async {
    final transaction = await _service.create(
      description: description,
      amount: amount,
      date: date,
      type: type,
      categoryUuid: categoryUuid,
    );

    await loadTransactions();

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
    final transaction = await _service.update(
      uuid: uuid,
      description: description,
      amount: amount,
      date: date,
      type: type,
      categoryUuid: categoryUuid,
    );

    await loadTransactions();

    return transaction;
  }

  Future<void> delete(String uuid) async {
    await _service.delete(uuid);

    await loadTransactions();
  }
}
