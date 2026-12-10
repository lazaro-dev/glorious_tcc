/// Converte um erro em uma mensagem legível para o usuário.
///
/// O [StateError] usado nas regras de negócio exibe o prefixo "Bad state:"
/// em `toString()`; aqui é exibida apenas a mensagem.
String readableError(Object error) {
  if (error is StateError) return error.message;

  return error.toString();
}
