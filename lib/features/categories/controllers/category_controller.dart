
import 'package:flutter/foundation.dart' hide Category;
import 'package:glorious_tcc/core/enums/transaction_type.dart';
import 'package:glorious_tcc/features/categories/entities/category.dart';
import 'package:glorious_tcc/features/categories/services/category_service.dart';
import 'package:glorious_tcc/core/errors/error_message.dart';

class CategoryController extends ChangeNotifier {
  final CategoryService _service;

  CategoryController({
    required CategoryService service,
  }) : _service = service;

  List<Category> _categories = [];
  TransactionType? _selectedType;

  bool _isLoading = false;
  String? _errorMessage;

  List<Category> get categories => _categories;
  TransactionType? get selectedType => _selectedType;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;

  Future<void> loadCategories() async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      _categories = await _service.findAll(type: _selectedType);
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
    await loadCategories();
  }

  Future<void> create({
    required String name,
    required TransactionType type,
  }) async {
    await _service.create(name: name, type: type);
    await loadCategories();
  }

  Future<void> update({
    required String uuid,
    required String name,
    required TransactionType type,
  }) async {
    await _service.update(
      uuid: uuid,
      name: name,
      type: type,
    );

    await loadCategories();
  }

  Future<void> delete(String uuid) async {
    await _service.delete(uuid);
    await loadCategories();
  }
}
