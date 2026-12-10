
import 'package:flutter/foundation.dart';
import 'package:glorious_tcc/core/enums/stock_movement_type.dart';
import 'package:glorious_tcc/features/inventory/entities/stock_movement.dart';
import 'package:glorious_tcc/features/inventory/services/stock_movement_service.dart';
import 'package:glorious_tcc/core/errors/error_message.dart';

class StockMovementController extends ChangeNotifier {
  final StockMovementService _service;

  StockMovementController({
    required StockMovementService service,
  }) : _service = service;

  List<StockMovement> _movements = [];

  bool _isLoading = false;
  String? _errorMessage;

  bool get isLoading => _isLoading;

  String? get errorMessage => _errorMessage;

  List<StockMovement> get movements => _movements;

  Future<void> loadMovements({
    String? productUuid,
    DateTime? startDate,
    DateTime? endDate,
  }) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      _movements = await _service.findAll(
        productUuid: productUuid,
        startDate: startDate,
        endDate: endDate,
      );
    } catch (error) {
      _errorMessage = readableError(error);
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<StockMovement> create({
    required String productUuid,
    required StockMovementType type,
    required double quantity,
    required DateTime date,
    String? description,
  }) async {
    final movement = await _service.create(
      productUuid: productUuid,
      type: type,
      quantity: quantity,
      date: date,
      description: description,
    );

    await loadMovements();

    return movement;
  }

  Future<StockMovement> update({
    required String uuid,
    required String productUuid,
    required StockMovementType type,
    required double quantity,
    required DateTime date,
    String? description,
  }) async {
    final movement = await _service.update(
      uuid: uuid,
      productUuid: productUuid,
      type: type,
      quantity: quantity,
      date: date,
      description: description,
    );

    await loadMovements();

    return movement;
  }

  Future<void> delete(String uuid) async {
    await _service.delete(uuid);
    await loadMovements();
  }

  Future<double> calculateBalance(String productUuid) {
    return _service.calculateBalance(productUuid);
  }
}
