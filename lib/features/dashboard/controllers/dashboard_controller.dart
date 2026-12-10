import 'package:flutter/foundation.dart';
import 'package:glorious_tcc/core/enums/transaction_type.dart';
import 'package:glorious_tcc/features/financial/entities/financial_transaction.dart';
import 'package:glorious_tcc/features/financial/services/financial_transaction_service.dart';
import 'package:glorious_tcc/features/inventory/services/product_service.dart';
import 'package:glorious_tcc/core/sync/services/sync_service.dart';
import 'package:glorious_tcc/core/errors/error_message.dart';

class DashboardController extends ChangeNotifier {
  final FinancialTransactionService _financialService;
  final ProductService _productService;
  final SyncService _syncService;

  DashboardController({
    required FinancialTransactionService financialService,
    required ProductService productService,
    required SyncService syncService,
  })  : _financialService = financialService,
        _productService = productService,
        _syncService = syncService;

  List<FinancialTransaction> _transactions = [];
  int _productCount = 0;

  bool _isLoading = false;
  String? _errorMessage;

  bool _isSyncing = false;
  String? _syncErrorMessage;

  bool get isSyncing => _isSyncing;

  String? get syncErrorMessage => _syncErrorMessage;

  int get balance => _transactions.fold(
        0,
        (total, transaction) {
          return total +
              (transaction.type == TransactionType.income
                  ? transaction.amount
                  : -transaction.amount);
        },
      );

  int get monthlyIncome => _monthlyTotal(TransactionType.income);

  int get monthlyExpenses => _monthlyTotal(TransactionType.expense);

  int get productCount => _productCount;

  bool get isLoading => _isLoading;

  String? get errorMessage => _errorMessage;

  int _monthlyTotal(TransactionType type) {
    final now = DateTime.now();

    return _transactions
        .where(
          (transaction) =>
              transaction.type == type &&
              transaction.date.year == now.year &&
              transaction.date.month == now.month,
        )
        .fold(0, (total, transaction) => total + transaction.amount);
  }

  Future<void> loadDashboard() async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final results = await Future.wait([
        _financialService.findAll(),
        _productService.findAll(),
      ]);

      _transactions = results[0] as List<FinancialTransaction>;
      _productCount = (results[1] as List).length;
    } catch (error) {
      _errorMessage = readableError(error);
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> synchronize() async {
    if (_isSyncing) return false;

    _isSyncing = true;
    _syncErrorMessage = null;
    notifyListeners();

    try {
      await _syncService.synchronize();
      await loadDashboard();

      return true;
    } catch (error) {
      _syncErrorMessage = readableError(error);
      return false;
    } finally {
      _isSyncing = false;
      notifyListeners();
    }
  }
}
