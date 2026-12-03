import 'package:flutter_test/flutter_test.dart';

import 'package:plotter/core/api/endereco_api.dart';

/// Testes de unidade da regra de comunicação segura (Etapa 8): o app só
/// fala com o servidor por HTTPS, exceto com o computador de
/// desenvolvimento em builds de depuração.
void main() {
  group('em produção (build de release)', () {
    test('aceita HTTPS e remove a barra final', () {
      // Arrange
      const endereco = 'https://api.plotter.com.br/';

      // Act
      final validado = EnderecoApi.validar(endereco, producao: true);

      // Assert
      expect(validado, 'https://api.plotter.com.br');
    });

    test('recusa HTTP mesmo para localhost', () {
      expect(
        () => EnderecoApi.validar('http://localhost:3000', producao: true),
        throwsA(
          isA<EnderecoInseguroException>().having(
            (e) => e.mensagem,
            'mensagem',
            contains('precisa usar HTTPS'),
          ),
        ),
      );
    });
  });

  group('em desenvolvimento (flutter run)', () {
    for (final local in [
      'http://10.0.2.2:3000',
      'http://localhost:3000',
      'http://127.0.0.1:3000',
    ]) {
      test('aceita HTTP para o computador de desenvolvimento: $local', () {
        expect(EnderecoApi.validar(local, producao: false), local);
      });
    }

    test('recusa HTTP para um endereço da rede', () {
      expect(
        () => EnderecoApi.validar('http://192.168.0.10:3000', producao: false),
        throwsA(
          isA<EnderecoInseguroException>().having(
            (e) => e.mensagem,
            'mensagem',
            contains('192.168.0.10'),
          ),
        ),
      );
    });

    test('aceita HTTPS para qualquer endereço', () {
      expect(
        EnderecoApi.validar('https://192.168.0.10:3000', producao: false),
        'https://192.168.0.10:3000',
      );
    });
  });

  test('recusa endereços malformados ou de outros protocolos', () {
    for (final invalido in [
      '',
      'api.plotter.com',
      'ftp://api.plotter.com',
      'https://',
    ]) {
      expect(
        () => EnderecoApi.validar(invalido, producao: false),
        throwsA(isA<EnderecoInseguroException>()),
        reason: invalido,
      );
    }
  });

  test('a mensagem de erro também aparece no toString', () {
    const erro = EnderecoInseguroException('motivo');
    expect(erro.toString(), contains('motivo'));
  });

  test(
    'o padrão de compilação é o emulador Android, aceito em desenvolvimento',
    () {
      expect(
        EnderecoApi.validar(EnderecoApi.definidoNaCompilacao, producao: false),
        'http://10.0.2.2:3000',
      );
    },
  );
}
