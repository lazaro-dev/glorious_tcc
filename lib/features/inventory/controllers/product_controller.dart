
import 'package:flutter/foundation.dart';
import 'package:glorious_tcc/features/inventory/entities/product.dart';
import 'package:glorious_tcc/features/inventory/services/product_service.dart';
import 'package:glorious_tcc/core/errors/error_message.dart';

class ProductController extends ChangeNotifier {
  final ProductService _service;

  ProductController({
    required ProductService service,
  }) : _service = service;

  List<Product> _products = [];

  bool _isLoading = false;
  String? _errorMessage;

  List<Product> get products => _products;

  bool get isLoading => _isLoading;

  String? get errorMessage => _errorMessage;

  Future<void> loadProducts() async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      _products = await _service.findAll();
    } catch (error) {
      _errorMessage = readableError(error);
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<Product> create({
    required String name,
    String? description,
    required String unit,
  }) async {
    final product = await _service.create(
      name: name,
      description: description,
      unit: unit,
    );

    await loadProducts();

    return product;
  }

  Future<Product> update({
    required String uuid,
    required String name,
    String? description,
    required String unit,
  }) async {
    final product = await _service.update(
      uuid: uuid,
      name: name,
      description: description,
      unit: unit,
    );

    await loadProducts();

    return product;
  }

  Future<void> delete(String uuid) async {
    await _service.delete(uuid);
    await loadProducts();
  }
}
