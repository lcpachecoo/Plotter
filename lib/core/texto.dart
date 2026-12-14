/// Remove os acentos mais comuns do português, para a busca encontrar
/// "calcario" ao procurar "Calcário".
String semAcento(String texto) {
  const de = 'áàâãäéèêëíìîïóòôõöúùûüç';
  const para = 'aaaaaeeeeiiiiooooouuuuc';
  final saida = StringBuffer();
  for (final letra in texto.split('')) {
    final i = de.indexOf(letra);
    saida.write(i < 0 ? letra : para[i]);
  }
  return saida.toString();
}

/// Itens de [opcoes] que contêm o [digitado], sem diferenciar maiúsculas,
/// minúsculas e acentos. Usado nas sugestões dos campos com lista.
Iterable<String> filtrarOpcoes(Iterable<String> opcoes, String digitado) {
  final busca = semAcento(digitado.trim().toLowerCase());
  return opcoes.where((o) => semAcento(o.toLowerCase()).contains(busca));
}
