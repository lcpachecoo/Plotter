/// Endereço da API recusado por não ser seguro.
class EnderecoInseguroException implements Exception {
  final String mensagem;

  const EnderecoInseguroException(this.mensagem);

  @override
  String toString() => 'EnderecoInseguroException: $mensagem';
}

/// Endereço do backend e a regra de comunicação segura (Etapa 8).
///
/// O endereço do servidor de produção não fica escrito no código: é
/// informado na compilação, com `--dart-define=API_URL=https://...`. Sem ele,
/// vale o padrão de desenvolvimento (o computador visto pelo emulador). Antes de usar, o app confere:
///
/// * **HTTPS** é sempre aceito;
/// * **HTTP** (sem criptografia) só é aceito em build de desenvolvimento e
///   para endereços em que o tráfego não sai do computador: `localhost` /
///   `127.0.0.1` (celular ligado por USB com `adb reverse`) e `10.0.2.2`
///   (emulador Android falando com o computador).
///
/// Em qualquer outro caso o app nem tenta se conectar, para que o token e os
/// dados da fazenda nunca trafeguem abertos por uma rede.
class EnderecoApi {
  EnderecoApi._();

  /// Valor definido na compilação. O padrão é o computador visto pelo
  /// emulador Android, em desenvolvimento.
  static const String definidoNaCompilacao = String.fromEnvironment(
    'API_URL',
    defaultValue: 'http://10.0.2.2:3000',
  );

  /// Endereços em que HTTP é tolerado durante o desenvolvimento.
  static const Set<String> hostsLocais = {'localhost', '127.0.0.1', '10.0.2.2'};

  /// Confere [endereco] e devolve-o sem a barra final.
  ///
  /// [producao] deve ser `true` no build de release (`kReleaseMode`), em
  /// que só HTTPS é aceito.
  static String validar(String endereco, {required bool producao}) {
    final uri = Uri.tryParse(endereco.trim());
    if (uri == null || !uri.hasAuthority || uri.host.isEmpty) {
      throw EnderecoInseguroException(
        'O endereço do servidor "$endereco" não é válido. '
        'Use, por exemplo, --dart-define=API_URL=https://api.exemplo.com',
      );
    }

    final seguro = uri.scheme == 'https';
    final localEmDesenvolvimento =
        uri.scheme == 'http' && !producao && hostsLocais.contains(uri.host);
    if (!seguro && !localEmDesenvolvimento) {
      throw EnderecoInseguroException(
        producao
            ? 'O servidor precisa usar HTTPS. Endereço recebido: $endereco'
            : 'HTTP sem criptografia só é permitido para localhost ou '
                  '10.0.2.2 durante o desenvolvimento. Use HTTPS para '
                  '"${uri.host}".',
      );
    }

    final texto = uri.toString();
    return texto.endsWith('/') ? texto.substring(0, texto.length - 1) : texto;
  }
}
