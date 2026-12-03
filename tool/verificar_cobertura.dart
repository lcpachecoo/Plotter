// Verifica a cobertura de testes do app (Etapa 8).
//
// Uso (na raiz do projeto):
//   flutter test --coverage
//   dart run tool/verificar_cobertura.dart          (mínimo padrão: 70%)
//   dart run tool/verificar_cobertura.dart 80       (outro mínimo)
//
// Lê coverage/lcov.info, mostra a cobertura de cada arquivo de lib/ e
// termina com erro (código 1) se o total ficar abaixo do mínimo. Arquivos de
// lib/ que nenhum teste carregou não aparecem no lcov.info; aqui eles entram
// como 0% para o total não parecer maior do que é.

import 'dart:io';

const _minimoPadrao = 70.0;

void main(List<String> argumentos) {
  final minimo = argumentos.isEmpty
      ? _minimoPadrao
      : double.parse(argumentos.first);
  final relatorio = File('coverage/lcov.info');
  if (!relatorio.existsSync()) {
    stderr.writeln(
      'coverage/lcov.info não existe. Rode: flutter test --coverage',
    );
    exit(2);
  }

  final porArquivo = _lerLcov(relatorio.readAsLinesSync());
  for (final arquivo in _arquivosDeLib()) {
    porArquivo.putIfAbsent(
      arquivo,
      () => (cobertas: 0, total: _linhasDeCodigo(arquivo)),
    );
  }

  final linhas = porArquivo.entries.toList()
    ..sort((a, b) => _percentual(a.value).compareTo(_percentual(b.value)));
  var cobertas = 0;
  var total = 0;
  stdout.writeln('Cobertura por arquivo (linhas cobertas / linhas de código):');
  for (final MapEntry(key: arquivo, value: contagem) in linhas) {
    cobertas += contagem.cobertas;
    total += contagem.total;
    final pct = _percentual(contagem).toStringAsFixed(1).padLeft(6);
    final numeros = '${contagem.cobertas}/${contagem.total}'.padLeft(9);
    stdout.writeln('$pct%  $numeros  $arquivo');
  }

  final geral = total == 0 ? 0.0 : cobertas * 100 / total;
  stdout.writeln(
    '\nTotal: ${geral.toStringAsFixed(1)}% ($cobertas de $total linhas, '
    '${linhas.length} arquivos). Mínimo exigido: ${minimo.toStringAsFixed(0)}%.',
  );
  if (geral < minimo) {
    stderr.writeln('Cobertura abaixo do mínimo.');
    exit(1);
  }
  stdout.writeln('Cobertura OK.');
}

typedef _Contagem = ({int cobertas, int total});

double _percentual(_Contagem c) =>
    c.total == 0 ? 100 : c.cobertas * 100 / c.total;

Map<String, _Contagem> _lerLcov(List<String> linhas) {
  final resultado = <String, _Contagem>{};
  String? arquivo;
  var total = 0;
  var cobertas = 0;
  for (final linha in linhas) {
    if (linha.startsWith('SF:')) {
      arquivo = _normalizar(linha.substring(3));
    } else if (linha.startsWith('LF:')) {
      total = int.parse(linha.substring(3));
    } else if (linha.startsWith('LH:')) {
      cobertas = int.parse(linha.substring(3));
    } else if (linha == 'end_of_record' && arquivo != null) {
      resultado[arquivo] = (cobertas: cobertas, total: total);
    }
  }
  return resultado;
}

Iterable<String> _arquivosDeLib() =>
    Directory('lib')
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart'))
        .map((f) => _normalizar(f.path));

String _normalizar(String caminho) {
  final barras = caminho.replaceAll(r'\', '/');
  final inicio = barras.indexOf('lib/');
  return inicio < 0 ? barras : barras.substring(inicio);
}

// Estimativa para arquivos sem nenhum teste: linhas que não são vazias,
// comentários, imports ou só chaves.
int _linhasDeCodigo(String arquivo) => File(arquivo)
    .readAsLinesSync()
    .map((l) => l.trim())
    .where(
      (l) =>
          l.isNotEmpty &&
          !l.startsWith('//') &&
          !l.startsWith('import ') &&
          !RegExp(r'^[\]\)\};,]+$').hasMatch(l),
    )
    .length;
