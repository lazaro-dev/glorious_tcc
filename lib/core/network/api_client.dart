import 'package:dio/dio.dart';
import 'package:glorious_tcc/core/errors/api_exception.dart';

class ApiClient {
  final Dio dio;

  ApiClient({
    required String baseUrl,
  }) : dio = Dio(
          BaseOptions(
            baseUrl: baseUrl,
            connectTimeout: const Duration(seconds: 15),
            receiveTimeout: const Duration(seconds: 15),
            sendTimeout: const Duration(seconds: 15),
            contentType: Headers.jsonContentType,
            responseType: ResponseType.json,
          ),
        ) {
    dio.interceptors.add(
      InterceptorsWrapper(
        onError: (error, handler) {
          final apiException = _mapError(error);

          handler.reject(
            error.copyWith(
              error: apiException,
              message: apiException.message,
            ),
          );
        },
      ),
    );
  }

  ApiException _mapError(DioException error) {
    switch (error.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
        return const ApiException(
          message: 'A conexão demorou muito para responder.',
        );
      case DioExceptionType.transformTimeout:
        return const ApiException(
          message: 'O tempo limite para processar a resposta foi excedido.',
        );

      case DioExceptionType.connectionError:
        return const ApiException(
          message: 'Sem conexão com a internet. Tente novamente.',
        );

      case DioExceptionType.badResponse:
        return _mapStatusCode(error.response?.statusCode);

      case DioExceptionType.cancel:
        return const ApiException(
          message: 'A operação foi cancelada.',
        );

      case DioExceptionType.badCertificate:
        return const ApiException(
          message: 'Não foi possível estabelecer uma conexão segura.',
        );

      case DioExceptionType.unknown:
        return const ApiException(
          message: 'Ocorreu um erro inesperado. Tente novamente.',
        );
    }
  }

  ApiException _mapStatusCode(int? statusCode) {
    switch (statusCode) {
      case 400:
        return const ApiException(
          message: 'Não foi possível processar a solicitação.',
          statusCode: 400,
        );

      case 401:
        return const ApiException(
          message: 'Sua sessão expirou. Faça login novamente.',
          statusCode: 401,
        );

      case 403:
        return const ApiException(
          message: 'Você não tem permissão para realizar esta operação.',
          statusCode: 403,
        );

      case 404:
        return const ApiException(
          message: 'O recurso solicitado não foi encontrado.',
          statusCode: 404,
        );

      default:
        if (statusCode != null && statusCode >= 500) {
          return const ApiException(
            message: 'Não foi possível concluir a operação no servidor.',
            statusCode: 500,
          );
        }

        return ApiException(
          message: 'Ocorreu um erro na comunicação com o servidor.',
          statusCode: statusCode,
        );
    }
  }
}
