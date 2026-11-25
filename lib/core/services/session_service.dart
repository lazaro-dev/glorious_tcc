
import 'package:flutter/foundation.dart';
import 'package:glorious_tcc/core/enums/session_mode.dart';
import 'package:glorious_tcc/features/auth/entities/auth_session.dart';
import 'package:glorious_tcc/features/auth/entities/user.dart';



class SessionService extends ChangeNotifier {
  User? _currentUser;
  String? _accessToken;
  SessionMode? _sessionMode;

  User? get currentUser => _currentUser;

  String? get currentUserUuid => _currentUser?.uuid;

  String? get accessToken => _accessToken;

  SessionMode? get sessionMode => _sessionMode;

  bool get isAuthenticated => _currentUser != null;

  bool get isOnline => _sessionMode == SessionMode.online;

  bool get isOffline => _sessionMode == SessionMode.offline;

  User get requireCurrentUser {
    final user = _currentUser;

    if (user == null) {
      throw StateError('Nenhum usuário autenticado.');
    }

    return user;
  }

  String get requireCurrentUserUuid => requireCurrentUser.uuid;

  String get requireAccessToken {
    if (!isOnline || _accessToken == null || _accessToken!.isEmpty) {
      throw StateError('Não existe um token de acesso disponível.');
    }

    return _accessToken!;
  }

  void startOnlineSession(AuthSession session) {
    _currentUser = session.user;
    _accessToken = session.accessToken;
    _sessionMode = SessionMode.online;

    notifyListeners();
  }

  void startOfflineSession(User user) {
    _currentUser = user;
    _accessToken = null;
    _sessionMode = SessionMode.offline;

    notifyListeners();
  }

  void endSession() {
    _currentUser = null;
    _accessToken = null;
    _sessionMode = null;

    notifyListeners();
  }
}
