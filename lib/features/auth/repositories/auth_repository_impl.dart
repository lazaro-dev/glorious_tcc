import 'package:dio/dio.dart';
import 'package:glorious_tcc/core/network/api_client.dart';
import 'package:glorious_tcc/core/network/api_endpoints.dart';
import 'package:glorious_tcc/features/auth/entities/auth_session.dart';
import 'package:glorious_tcc/features/auth/entities/user.dart';
import 'package:glorious_tcc/features/auth/exceptions/auth_exceptions.dart';
import 'package:glorious_tcc/features/auth/repositories/auth_repository.dart';

class AuthRepositoryImpl implements AuthRepository {
  final ApiClient _apiClient;

  AuthRepositoryImpl({
    required ApiClient apiClient,
  }) : _apiClient = apiClient;

  @override
  Future<AuthSession> login({
    required String email,
    required String password,
  }) async {
    try {
      final response = await _apiClient.dio.post(
        ApiEndpoints.login,
        data: {
          'email': email,
          'password': password,
        },
      );

      return _fromMap(response.data);
    } on DioException catch (error) {
      throw _handleError(error);
    } on AuthException {
      rethrow;
    } catch (_) {
      throw const AuthServerException(
        'Não foi possível processar a resposta do servidor.',
      );
    }
  }

  @override
  Future<AuthSession> register({
    required String name,
    required String email,
    required String password,
  }) async {
    try {
      final response = await _apiClient.dio.post(
        ApiEndpoints.register,
        data: {
          'name': name,
          'email': email,
          'password': password,
        },
      );

      return _fromMap(response.data);
    } on DioException catch (error) {
      throw _handleError(error);
    } on AuthException {
      rethrow;
    } catch (_) {
      throw const AuthServerException(
        'Não foi possível processar a resposta do servidor.',
      );
    }
  }

  AuthSession _fromMap(dynamic data) {
    if (data is! Map<String, dynamic>) {
      throw const AuthServerException(
        'Formato de resposta inválido.',
      );
    }

    final userData = data['user'];

    if (userData is! Map<String, dynamic>) {
      throw const AuthServerException(
        'Dados do usuário ausentes na resposta.',
      );
    }

    final token = data['token'];

    if (token is! String || token.isEmpty) {
      throw const AuthServerException(
        'Token de acesso ausente na resposta.',
      );
    }

    final user = User(
      uuid: userData['uuid'] as String,
      name: userData['name'] as String?,
      email: userData['email'] as String,
      createdAt: DateTime.parse(
        userData['createdAt'] as String,
      ),
    );

    return AuthSession(
      user: user,
      accessToken: token,
    );
  }

  AuthException _handleError(DioException error) {
    if (error.response == null) {
      switch (error.type) {
        case DioExceptionType.connectionTimeout:
        case DioExceptionType.sendTimeout:
        case DioExceptionType.receiveTimeout:
        case DioExceptionType.connectionError:
        case DioExceptionType.unknown:
          return const NetworkException(
            'Não foi possível conectar ao servidor.',
          );

        default:
          return const AuthServerException(
            'Falha na comunicação com o servidor.',
          );
      }
    }

    switch (error.response?.statusCode) {
      case 400:
        final message = error.response?.data is Map
            ? error.response?.data['message']?.toString()
            : null;

        if (message?.contains('Já existe um usuário cadastrado') == true) {
          return const EmailAlreadyExistsException(
            'Este e-mail já está cadastrado.',
          );
        }

        return const AuthExceptionApp(
          'Os dados enviados são inválidos.',
        );
      case 422:
        return const AuthExceptionApp(
          'Os dados enviados são inválidos.',
        );

      case 401:
        return const InvalidCredentialsException(
          'E-mail ou senha inválidos.',
        );

      case 409:
        return const EmailAlreadyExistsException(
          'Este e-mail já está cadastrado.',
        );

      default:
        return const AuthServerException(
          'Ocorreu um erro no servidor.',
        );
    }
  }
}
