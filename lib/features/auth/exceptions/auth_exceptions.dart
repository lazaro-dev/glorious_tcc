abstract class AuthException implements Exception {
  final String message;

  const AuthException(this.message);

  @override
  String toString() => message;
}

class AuthExceptionApp extends AuthException {
  const AuthExceptionApp(super.message);
}

class NetworkException extends AuthException {
  const NetworkException(super.message);
}

class InvalidCredentialsException extends AuthException {
  const InvalidCredentialsException(super.message);
}

class EmailAlreadyExistsException extends AuthException {
  const EmailAlreadyExistsException(super.message);
}

class AuthServerException extends AuthException {
  const AuthServerException(super.message);
}

class OfflineAuthenticationUnavailableException extends AuthException {
  const OfflineAuthenticationUnavailableException(super.message);
}