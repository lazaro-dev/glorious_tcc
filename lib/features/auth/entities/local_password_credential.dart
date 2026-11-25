class LocalPasswordCredential {
  final String salt;
  final String verifier;
  final String algorithm;
  final int iterations;

  const LocalPasswordCredential({
    required this.salt,
    required this.verifier,
    required this.algorithm,
    required this.iterations,
  });

  Map<String, dynamic> toMap() {
    return {
      'salt': salt,
      'verifier': verifier,
      'algorithm': algorithm,
      'iterations': iterations,
    };
  }

  factory LocalPasswordCredential.fromMap(Map<String, dynamic> map) {
    return LocalPasswordCredential(
      salt: map['salt'] as String,
      verifier: map['verifier'] as String,
      algorithm: map['algorithm'] as String,
      iterations: map['iterations'] as int,
    );
  }
}