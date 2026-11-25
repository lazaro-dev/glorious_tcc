import 'package:dio/dio.dart';
import 'package:glorious_tcc/core/network/api_client.dart';
import 'package:glorious_tcc/core/sync/entities/sync_change.dart';
import 'package:glorious_tcc/core/sync/entities/sync_pull_response.dart';
import 'package:glorious_tcc/core/sync/entities/sync_response.dart';
import 'package:glorious_tcc/core/sync/repositories/sync_repository.dart';
import 'package:glorious_tcc/features/auth/services/token_storage.dart';

class SyncRepositoryImpl implements SyncRepository {
  final ApiClient _apiClient;
  final TokenStorage _tokenStorage;

  SyncRepositoryImpl({
    required ApiClient apiClient,
    required TokenStorage tokenStorage,
  })  : _apiClient = apiClient,
        _tokenStorage = tokenStorage;

  static const String _endpoint = '/api/v1/sync';

  @override
  Future<SyncResponse> push({
    required List<SyncChange> changes,
  }) async {
    final token = await _requireToken();

    final response = await _apiClient.dio.post(
      _endpoint,
      data: {
        'changes': changes.map((change) => change.toJson()).toList(),
      },
      options: Options(
        headers: {
          'Authorization': 'Bearer $token',
        },
      ),
    );

    return SyncResponse.fromJson(
      Map<String, dynamic>.from(response.data as Map),
    );
  }

  @override
  Future<SyncPullResponse> pull({
    String? cursor,
    int limit = 100,
  }) async {
    final token = await _requireToken();

    final response = await _apiClient.dio.get(
      _endpoint,
      queryParameters: {
        if (cursor != null) 'cursor': cursor,
        'limit': limit,
      },
      options: Options(
        headers: {
          'Authorization': 'Bearer $token',
        },
      ),
    );

    return SyncPullResponse.fromJson(
      Map<String, dynamic>.from(response.data as Map),
    );
  }

  Future<String> _requireToken() async {
    final token = await _tokenStorage.read();

    if (token == null || token.isEmpty) {
      throw StateError('Token de autenticação não encontrado.');
    }

    return token;
  }
}