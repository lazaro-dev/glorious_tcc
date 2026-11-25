
import 'package:glorious_tcc/core/enums/sync_status.dart';
import 'package:glorious_tcc/core/enums/transaction_type.dart';
import 'package:glorious_tcc/core/services/session_service.dart';
import 'package:glorious_tcc/features/categories/entities/category.dart';
import 'package:glorious_tcc/features/categories/repositories/category_repository.dart';
import 'package:uuid/uuid.dart';


class CategoryService {
  final CategoryRepository _repository;
  final SessionService _sessionService;

  final Uuid _uuid = const Uuid();

  CategoryService({
    required CategoryRepository repository,
    required SessionService sessionService,
  })  : _repository = repository,
        _sessionService = sessionService;

  Future<Category> create({
    required String name,
    required TransactionType type,
  }) async {
    final normalizedName = name.trim();

    if (normalizedName.isEmpty) {
      throw ArgumentError('O nome da categoria é obrigatório.');
    }

    final now = DateTime.now().toUtc();

    final category = Category(
      uuid: _uuid.v4(),
      name: normalizedName,
      type: type,
      userUuid: _sessionService.requireCurrentUserUuid,
      createdAt: now,
      updatedAt: now,
    );

    await _repository.create(category);

    return category;
  }

  Future<Category> update({
    required String uuid,
    required String name,
    required TransactionType type,
  }) async {
    final normalizedName = name.trim();

    if (normalizedName.isEmpty) {
      throw ArgumentError('O nome da categoria é obrigatório.');
    }

    final userUuid = _sessionService.requireCurrentUserUuid;

    final existingCategory = await _repository.findByUuid(
      uuid: uuid,
      userUuid: userUuid,
    );

    if (existingCategory == null || existingCategory.isDeleted) {
      throw StateError('Categoria não encontrada.');
    }

    final updatedCategory = Category(
      uuid: existingCategory.uuid,
      name: normalizedName,
      type: type,
      userUuid: existingCategory.userUuid,
      createdAt: existingCategory.createdAt,
      updatedAt: DateTime.now().toUtc(),
      syncStatus: SyncStatus.pending,
      synchronizedAt: null,
    );

    await _repository.update(updatedCategory);

    return updatedCategory;
  }

  Future<void> delete(String uuid) async {
    final userUuid = _sessionService.requireCurrentUserUuid;

    final category = await _repository.findByUuid(
      uuid: uuid,
      userUuid: userUuid,
    );

    if (category == null || category.isDeleted) {
      throw StateError('Categoria não encontrada.');
    }

    await _repository.softDelete(
      uuid: uuid,
      userUuid: userUuid,
      deletedAt: DateTime.now().toUtc(),
    );
  }

  Future<Category?> findByUuid(String uuid) async {
    final userUuid = _sessionService.requireCurrentUserUuid;

    final category = await _repository.findByUuid(
      uuid: uuid,
      userUuid: userUuid,
    );

    if (category == null || category.isDeleted) {
      return null;
    }

    return category;
  }

  Future<List<Category>> findAll({
    TransactionType? type,
  }) async {
    final userUuid = _sessionService.requireCurrentUserUuid;

    return _repository.findAll(
      userUuid: userUuid,
      type: type,
    );
  }
}
