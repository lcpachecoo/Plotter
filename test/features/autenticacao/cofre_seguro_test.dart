import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'package:plotter/features/autenticacao/cofre_seguro.dart';

import '../../apoio/login_falso.dart';

/// Mock do armazenamento seguro (Aula 22: dublês para isolar o mundo
/// externo). Simula o Keystore/Keychain falhando.
class _ArmazenamentoMock extends Mock implements FlutterSecureStorage {}

/// Testes do cofre do token (Etapa 8).
void main() {
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));

  test('guarda, lê e apaga o token e o usuário', () async {
    // Arrange
    final cofre = CofreSeguro();
    final token = tokenDeTeste();

    // Act
    await cofre.salvar(token, usuarioDeTeste);
    final lida = await cofre.ler();
    await cofre.apagar();

    // Assert
    expect(lida?.token, token);
    expect(lida?.usuario.nome, usuarioDeTeste.nome);
    expect(await cofre.ler(), isNull);
  });

  test('a senha nunca é guardada', () async {
    final valores = <String, String>{};
    FlutterSecureStorage.setMockInitialValues(valores);

    await CofreSeguro().salvar(tokenDeTeste(), usuarioDeTeste);

    expect(valores.keys, unorderedEquals(['sessao_token', 'sessao_usuario']));
    expect(valores.values.join(), isNot(contains(senhaDeTeste)));
  });

  test('sem sessão salva devolve null', () async {
    expect(await CofreSeguro().ler(), isNull);
  });

  test('conteúdo corrompido é descartado', () async {
    final valores = {'sessao_token': 'abc', 'sessao_usuario': '{quebrado'};
    FlutterSecureStorage.setMockInitialValues(valores);

    expect(await CofreSeguro().ler(), isNull);
    expect(valores, isEmpty, reason: 'o cofre foi limpo');
  });

  test(
    'falha do Keystore/Keychain ao ler ou apagar não derruba o app',
    () async {
      // Arrange: o sistema recusa qualquer acesso ao cofre.
      final armazenamento = _ArmazenamentoMock();
      when(() => armazenamento.read(key: any(named: 'key')))
          .thenThrow(Exception('Keystore indisponível'));
      when(() => armazenamento.delete(key: any(named: 'key')))
          .thenThrow(Exception('Keystore indisponível'));
      final cofre = CofreSeguro(armazenamento);

      // Act + Assert
      expect(await cofre.ler(), isNull);
      await cofre.apagar();
      verify(() => armazenamento.delete(key: 'sessao_token')).called(2);
    },
  );
}
