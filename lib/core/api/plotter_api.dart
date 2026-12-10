import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import 'package:plotter/core/modelos/insumo.dart';
import 'package:plotter/core/modelos/registro.dart';
import 'package:plotter/core/modelos/responsavel.dart';
import 'package:plotter/core/modelos/talhao.dart';
import 'package:plotter/core/modelos/usuario.dart';

/// Falha ao falar com o backend, já com uma mensagem pronta para o usuário.
///
/// As telas não precisam conhecer códigos HTTP: basta exibir [mensagem].
class ApiException implements Exception {
  final String mensagem;

  /// Problemas por campo devolvidos pela validação do servidor (status 400).
  final Map<String, String> campos;

  /// `true` quando o servidor não pôde ser alcançado (sem rede, servidor
  /// desligado ou tempo esgotado), e não quando ele recusou o pedido.
  final bool semConexao;

  /// `true` quando o servidor recusou o token (401): a sessão expirou ou é
  /// inválida e o usuário precisa entrar de novo.
  final bool naoAutorizado;

  const ApiException(
    this.mensagem, {
    this.campos = const {},
    this.semConexao = false,
    this.naoAutorizado = false,
  });

  @override
  String toString() => 'ApiException: $mensagem';
}

/// Mensagem a exibir para um erro qualquer: a da API quando houver, ou
/// [padrao] para falhas inesperadas.
String mensagemDeErro(Object erro, String padrao) =>
    erro is ApiException ? erro.mensagem : padrao;

/// Resposta do login: o token da sessão e quem entrou.
typedef RespostaLogin = ({String token, Usuario usuario});

/// Cliente da API REST do Plotter (pasta `backend/`).
///
/// Cada método corresponde a uma rota e devolve os modelos do app já
/// convertidos do JSON. Qualquer falha vira uma [ApiException].
///
/// Etapa 8: depois do login, a `Sessao` entrega o token com [usarToken] e ele
/// passa a seguir em todas as requisições no cabeçalho
/// `Authorization: Bearer <token>`. Se o servidor recusar o token (401), o
/// cliente avisa a sessão por [aoSessaoExpirada].
class PlotterApi {
  PlotterApi({
    required this.baseUrl,
    http.Client? client,
    // 60 s: no plano gratuito do Render a API "dorme" sem uso e leva de 30 a
    // 60 s para acordar. Com 8 s, a primeira requisição sempre esgotava.
    this.tempoLimite = const Duration(seconds: 60),
  }) : _client = client ?? http.Client();

  /// Endereço da API já conferido por `EnderecoApi.validar` (HTTPS fora do
  /// desenvolvimento local).
  final String baseUrl;
  final Duration tempoLimite;
  final http.Client _client;

  /// Token JWT da sessão atual. Fica só em memória; o armazenamento
  /// persistente (criptografado) é responsabilidade do `CofreSeguro`.
  String? _token;

  /// Chamado quando o servidor recusa o token enviado (sessão expirada).
  void Function()? aoSessaoExpirada;

  bool get temToken => _token != null;

  /// Passa a enviar [token] nas próximas requisições (`null` para parar).
  void usarToken(String? token) => _token = token;

  // -------------------------------------------------------------------------
  // Autenticação (Etapa 8)
  // -------------------------------------------------------------------------

  /// Troca e-mail e senha por um token (`POST /auth/login`). Credenciais
  /// erradas chegam como [ApiException] com a mensagem do servidor.
  Future<RespostaLogin> entrar(String email, String senha) async =>
      _acesso('/auth/login', {'email': email, 'senha': senha});

  /// Cria uma conta (`POST /auth/cadastro`). A resposta é igual à do login:
  /// a conta nova já entra. E-mail repetido chega como [ApiException] com o
  /// motivo no campo `email`.
  Future<RespostaLogin> cadastrar(String nome, String email, String senha) =>
      _acesso('/auth/cadastro', {'nome': nome, 'email': email, 'senha': senha});

  Future<RespostaLogin> _acesso(
    String caminho,
    Map<String, Object?> corpo,
  ) async {
    final dados = await enviar(
      'POST',
      caminho,
      corpo: corpo,
      autenticar: false,
    );
    try {
      final mapa = dados as Map<String, Object?>;
      return (
        token: mapa['token'] as String,
        usuario: Usuario.fromJson(mapa['usuario'] as Map<String, Object?>),
      );
    } catch (_) {
      throw const ApiException('O servidor enviou uma resposta inválida.');
    }
  }

  // -------------------------------------------------------------------------
  // Talhões
  // -------------------------------------------------------------------------

  Future<List<Talhao>> listarTalhoes() async {
    final lista = await enviar('GET', '/talhoes') as List<Object?>;
    return lista.cast<Map<String, Object?>>().map(Talhao.fromJson).toList();
  }

  Future<Talhao> criarTalhao(Talhao talhao) async =>
      Talhao.fromJson(await _objeto('POST', '/talhoes', talhao.toJson()));

  Future<Talhao> atualizarTalhao(Talhao talhao) async => Talhao.fromJson(
    await _objeto('PUT', '/talhoes/${talhao.id}', talhao.toJson()),
  );

  /// Devolve quantos registros foram removidos junto com o talhão.
  Future<int> removerTalhao(int id) async {
    final resposta = await _objeto('DELETE', '/talhoes/$id');
    return resposta['registrosRemovidos'] as int;
  }

  // -------------------------------------------------------------------------
  // Registros
  // -------------------------------------------------------------------------

  Future<List<Registro>> listarRegistros() async {
    final lista = await enviar('GET', '/registros') as List<Object?>;
    return lista.cast<Map<String, Object?>>().map(Registro.fromJson).toList();
  }

  Future<Registro> criarRegistro(Registro registro) async =>
      Registro.fromJson(await _objeto('POST', '/registros', registro.toJson()));

  Future<Registro> atualizarRegistro(Registro registro) async =>
      Registro.fromJson(
        await _objeto('PUT', '/registros/${registro.id}', registro.toJson()),
      );

  Future<void> removerRegistro(int id) => enviar('DELETE', '/registros/$id');

  // -------------------------------------------------------------------------
  // Catálogo de insumos e pessoas responsáveis
  // -------------------------------------------------------------------------

  /// Catálogo completo (`GET /insumos`): o app guarda uma cópia e filtra as
  /// sugestões enquanto o usuário digita, mesmo sem internet.
  Future<List<Insumo>> listarInsumos() async {
    final lista = await enviar('GET', '/insumos') as List<Object?>;
    return lista.cast<Map<String, Object?>>().map(Insumo.fromJson).toList();
  }

  Future<List<Responsavel>> listarResponsaveis() async {
    final lista = await enviar('GET', '/responsaveis') as List<Object?>;
    return lista
        .cast<Map<String, Object?>>()
        .map(Responsavel.fromJson)
        .toList();
  }

  Future<Responsavel> criarResponsavel(String nome) async =>
      Responsavel.fromJson(
        await _objeto('POST', '/responsaveis', {'nome': nome}),
      );

  // -------------------------------------------------------------------------
  // Comunicação
  // -------------------------------------------------------------------------

  /// Faz a requisição e devolve o corpo da resposta já decodificado.
  ///
  /// Público para as funcionalidades com rotas próprias (ex.: a previsão do
  /// tempo, em `features/clima`). Com [autenticar], envia o token da sessão.
  Future<Object?> enviar(
    String metodo,
    String caminho, {
    Map<String, Object?>? corpo,
    bool autenticar = true,
  }) async {
    final requisicao = http.Request(metodo, Uri.parse('$baseUrl$caminho'))
      ..headers['Accept'] = 'application/json';
    final token = autenticar ? _token : null;
    if (token != null) requisicao.headers['Authorization'] = 'Bearer $token';
    if (corpo != null) {
      requisicao.headers['Content-Type'] = 'application/json; charset=utf-8';
      requisicao.body = jsonEncode(corpo);
    }

    final http.Response resposta;
    try {
      resposta = await http.Response.fromStream(
        await _client.send(requisicao).timeout(tempoLimite),
      );
    } on TimeoutException {
      throw const ApiException(
        'O servidor demorou para responder. Verifique a conexão e tente novamente.',
        semConexao: true,
      );
    } on http.ClientException {
      // Sem rede, servidor desligado ou endereço errado.
      throw const ApiException(
        'Sem conexão com o servidor. Verifique a internet e tente novamente.',
        semConexao: true,
      );
    } on TlsException {
      // HTTPS recusado: certificado vencido, de outro site ou autoassinado
      // sem estar instalado, ou uma rede (ex.: Wi-Fi de hotel) interceptando
      // a conexão. Por segurança, o app não continua.
      throw const ApiException(
        'Não foi possível criar uma conexão segura com o servidor: o '
        'certificado dele não é confiável.',
        semConexao: true,
      );
    } on IOException {
      // Outras falhas de rede de baixo nível (ex.: conexão cortada no meio).
      throw const ApiException(
        'A conexão com o servidor foi interrompida. Tente novamente.',
        semConexao: true,
      );
    }

    final texto = utf8.decode(resposta.bodyBytes);
    final dados = texto.isEmpty ? null : _decodificar(texto);

    if (resposta.statusCode >= 200 && resposta.statusCode < 300) return dados;

    final erro = _erroDaResposta(resposta.statusCode, dados);
    // Token recusado: a sessão acabou (expirou ou o servidor trocou o
    // segredo). Quem cuida da sessão decide o que fazer (voltar ao login).
    if (erro.naoAutorizado && token != null) aoSessaoExpirada?.call();
    throw erro;
  }

  /// [enviar] para rotas que respondem com um objeto JSON.
  Future<Map<String, Object?>> _objeto(
    String metodo,
    String caminho, [
    Map<String, Object?>? corpo,
  ]) async =>
      await enviar(metodo, caminho, corpo: corpo) as Map<String, Object?>;

  static Object? _decodificar(String texto) {
    try {
      return jsonDecode(texto);
    } on FormatException {
      throw const ApiException('O servidor enviou uma resposta inválida.');
    }
  }

  /// Converte a resposta de erro da API (`{erro, campos}`) em exceção.
  static ApiException _erroDaResposta(int status, Object? dados) {
    final mapa = dados is Map<String, Object?>
        ? dados
        : const <String, Object?>{};
    final campos =
        (mapa['campos'] as Map<String, Object?>?)?.map(
          (campo, motivo) => MapEntry(campo, '$motivo'),
        ) ??
        const <String, String>{};

    final mensagemDoServidor = mapa['erro'] is String
        ? mapa['erro'] as String
        : null;
    final mensagem = switch (status) {
      // Erro de validação: os motivos de cada campo dizem o que corrigir.
      400 when campos.isNotEmpty => campos.values.join(' '),
      // Login recusado ou sessão expirada: o servidor diz qual dos dois.
      401 => mensagemDoServidor ?? 'Sua sessão expirou. Entre novamente.',
      404 => 'Este item não existe mais no servidor. Atualize a lista.',
      // 502, 503 e 504: o servidor está no ar, mas o serviço externo que ele
      // consulta (previsão do tempo) falhou. A mensagem do servidor diz o
      // que houve (não configurado, limite de consultas, demora...).
      502 || 503 || 504 when mensagemDoServidor != null => mensagemDoServidor,
      >= 500 => 'O servidor encontrou um erro. Tente novamente em instantes.',
      _ => mensagemDoServidor ?? 'Não foi possível concluir a operação.',
    };
    return ApiException(mensagem, campos: campos, naoAutorizado: status == 401);
  }
}
