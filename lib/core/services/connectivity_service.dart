import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

/// Verifica periodicamente se o servidor da API está acessível.
///
/// Diferente do [SessionMode], que indica como o usuário foi autenticado
/// (online ou com a credencial local), este serviço indica a conectividade
/// real com o servidor no momento. Qualquer resposta HTTP é considerada
/// conexão disponível; falhas de rede ou tempo esgotado indicam ausência
/// de conexão.
class ConnectivityService extends ChangeNotifier {
  static const Duration checkInterval = Duration(seconds: 10);

  final Dio _dio;
  Timer? _timer;
  bool _isChecking = false;
  bool _disposed = false;

  /// `null` enquanto a primeira verificação não terminou.
  bool? _isServerReachable;

  ConnectivityService({
    required String baseUrl,
  }) : _dio = Dio(
          BaseOptions(
            baseUrl: baseUrl,
            connectTimeout: const Duration(seconds: 5),
            receiveTimeout: const Duration(seconds: 5),
            sendTimeout: const Duration(seconds: 5),
            validateStatus: (_) => true,
          ),
        );

  bool? get isServerReachable => _isServerReachable;

  void start() {
    checkNow();
    _timer ??= Timer.periodic(checkInterval, (_) => checkNow());
  }

  Future<bool> checkNow() async {
    if (_isChecking) return _isServerReachable ?? false;

    _isChecking = true;

    bool reachable;

    try {
      await _dio.get<void>('/');
      reachable = true;
    } catch (_) {
      reachable = false;
    } finally {
      _isChecking = false;
    }

    if (!_disposed && reachable != _isServerReachable) {
      _isServerReachable = reachable;
      debugPrint('[CONNECTIVITY] Servidor acessível: $reachable');
      notifyListeners();
    }

    return reachable;
  }

  @override
  void dispose() {
    _disposed = true;
    _timer?.cancel();
    _dio.close(force: true);
    super.dispose();
  }
}
