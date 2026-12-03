import 'package:flutter_test/flutter_test.dart';

import 'package:plotter/features/autenticacao/token_jwt.dart';

import '../../apoio/login_falso.dart';

/// Testes de unidade da leitura da validade do token JWT.
void main() {
  test('lê a data de expiração do conteúdo do token', () {
    // Arrange
    final vence = DateTime.utc(2026, 12, 10, 12);
    final token = tokenDeTeste(expiraEm: vence);

    // Act
    final lida = expiracaoDoJwt(token);

    // Assert
    expect(lida, vence);
  });

  test('token malformado ou sem validade devolve null', () {
    const semExp = 'eyJhbGciOiJIUzI1NiJ9.eyJzdWIiOiIxIn0.assinatura';
    const conteudoNaoJson = 'eyJhbGciOiJIUzI1NiJ9.bmFvLWpzb24.assinatura';
    const expTexto = 'eyJhbGciOiJIUzI1NiJ9.eyJleHAiOiJhbWFuaGEifQ.assinatura';

    for (final token in [
      '',
      'abc',
      'a.b',
      'a.b.c.d',
      semExp,
      conteudoNaoJson,
      expTexto,
    ]) {
      expect(expiracaoDoJwt(token), isNull, reason: token);
    }
  });
}
