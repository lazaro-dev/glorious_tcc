import 'dart:convert';
import 'dart:math';

import 'package:cryptography/cryptography.dart';
import 'package:glorious_tcc/features/auth/entities/local_password_credential.dart';

class PasswordHasher {
  static const String _algorithmName = 'pbkdf2-hmac-sha256';
  static const int _iterations = 200000;
  static const int _bits = 256;
  static const int _saltLength = 16;

  Future<LocalPasswordCredential> createCredential(
    String password,
  ) async {
    final random = Random.secure();

    final saltBytes = List<int>.generate(
      _saltLength,
      (_) => random.nextInt(256),
    );

    final verifierBytes = await _deriveKey(
      password: password,
      salt: saltBytes,
    );

    return LocalPasswordCredential(
      salt: base64Encode(saltBytes),
      verifier: base64Encode(verifierBytes),
      algorithm: _algorithmName,
      iterations: _iterations,
    );
  }

  Future<bool> verifyPassword({
    required String password,
    required LocalPasswordCredential credential,
  }) async {
    if (credential.algorithm != _algorithmName) {
      throw UnsupportedError('Algoritmo de hash não suportado.');
    }

    final saltBytes = base64Decode(credential.salt);
    final expectedVerifier = base64Decode(credential.verifier);

    final actualVerifier = await _deriveKey(
      password: password,
      salt: saltBytes,
      iterations: credential.iterations,
    );

    return _constantTimeEquals(
      actualVerifier,
      expectedVerifier,
    );
  }

  Future<List<int>> _deriveKey({
    required String password,
    required List<int> salt,
    int iterations = _iterations,
  }) async {
    final algorithm = Pbkdf2(
      macAlgorithm: Hmac.sha256(),
      iterations: iterations,
      bits: _bits,
    );

    final secretKey = await algorithm.deriveKey(
      secretKey: SecretKey(utf8.encode(password)),
      nonce: salt,
    );

    return secretKey.extractBytes();
  }

  bool _constantTimeEquals(List<int> a, List<int> b) {
    if (a.length != b.length) return false;

    var difference = 0;

    for (var i = 0; i < a.length; i++) {
      difference |= a[i] ^ b[i];
    }

    return difference == 0;
  }
}