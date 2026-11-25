
import 'package:glorious_tcc/core/enums/sync_status.dart';
import 'package:glorious_tcc/core/services/session_service.dart';
import 'package:glorious_tcc/features/inventory/entities/product.dart';
import 'package:glorious_tcc/features/inventory/repositories/product_repository.dart';
import 'package:uuid/uuid.dart';


class ProductService {
  final ProductRepository _repository;
  final SessionService _sessionService;

  final Uuid _uuid = const Uuid();

  ProductService({
    required ProductRepository repository,
    required SessionService sessionService,
  })  : _repository = repository,
        _sessionService = sessionService;

  Future<Product> create({
    required String name,
    String? description,
    required String unit,
  }) async {
    final normalizedName = name.trim();
    final normalizedUnit = unit.trim();

    if (normalizedName.isEmpty) {
      throw ArgumentError('O nome do produto é obrigatório.');
    }

    if (normalizedUnit.isEmpty) {
      throw ArgumentError('A unidade de medida é obrigatória.');
    }

    final now = DateTime.now().toUtc();

    final product = Product(
      uuid: _uuid.v4(),
      name: normalizedName,
      description: _normalizeDescription(description),
      unit: normalizedUnit,
      userUuid: _sessionService.requireCurrentUserUuid,
      createdAt: now,
      updatedAt: now,
    );

    await _repository.create(product);

    return product;
  }

  Future<Product> update({
    required String uuid,
    required String name,
    String? description,
    required String unit,
  }) async {
    final normalizedName = name.trim();
    final normalizedUnit = unit.trim();

    if (normalizedName.isEmpty) {
      throw ArgumentError('O nome do produto é obrigatório.');
    }

    if (normalizedUnit.isEmpty) {
      throw ArgumentError('A unidade de medida é obrigatória.');
    }

    final userUuid = _sessionService.requireCurrentUserUuid;

    final existing = await _repository.findByUuid(
      uuid: uuid,
      userUuid: userUuid,
    );

    if (existing == null || existing.isDeleted) {
      throw StateError('Produto não encontrado.');
    }

    final updated = Product(
      uuid: existing.uuid,
      name: normalizedName,
      description: _normalizeDescription(description),
      unit: normalizedUnit,
      userUuid: existing.userUuid,
      createdAt: existing.createdAt,
      updatedAt: DateTime.now().toUtc(),
      syncStatus: SyncStatus.pending,
      synchronizedAt: null,
    );

    await _repository.update(updated);

    return updated;
  }

  Future<void> delete(String uuid) async {
    final userUuid = _sessionService.requireCurrentUserUuid;

    final product = await _repository.findByUuid(
      uuid: uuid,
      userUuid: userUuid,
    );

    if (product == null || product.isDeleted) {
      throw StateError('Produto não encontrado.');
    }

    await _repository.softDelete(
      uuid: uuid,
      userUuid: userUuid,
      deletedAt: DateTime.now().toUtc(),
    );
  }

  Future<Product?> findByUuid(String uuid) async {
    final userUuid = _sessionService.requireCurrentUserUuid;

    final product = await _repository.findByUuid(
      uuid: uuid,
      userUuid: userUuid,
    );

    if (product == null || product.isDeleted) {
      return null;
    }

    return product;
  }

  Future<List<Product>> findAll() async {
    final userUuid = _sessionService.requireCurrentUserUuid;

    return _repository.findAll(
      userUuid: userUuid,
    );
  }

  String? _normalizeDescription(String? description) {
    final normalized = description?.trim();

    if (normalized == null || normalized.isEmpty) {
      return null;
    }

    return normalized;
  }
}
