import 'package:flutter_test/flutter_test.dart';

import 'package:plotter/main.dart' as app;

/// Teste do ponto de entrada (`main.dart`).
///
/// Nos testes não existe o banco SQLite do aparelho (só o SQLite via FFI que
/// os outros testes injetam). Isso permite verificar o tratamento de falha:
/// em vez de fechar sem explicação, o app mostra o que aconteceu.
void main() {
  testWidgets('sem acesso ao banco do aparelho, o app explica o problema', (
    tester,
  ) async {
    await tester.runAsync(app.main);
    await tester.pump();

    expect(
      find.textContaining('Não foi possível abrir os dados salvos'),
      findsOneWidget,
    );
  });
}
