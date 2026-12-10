import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:plotter/core/api/plotter_api.dart';
import 'package:plotter/core/modelos/usuario.dart';

/// Ferramentas de teste da autenticação (Etapa 8).
///
/// Credenciais e tokens daqui só existem nos testes: o servidor é simulado
/// por um [MockClient] e o token não tem assinatura válida (o app não
/// confere assinatura; quem confere é o backend, testado em
/// `backend/test/auth.test.ts`).

const emailDeTeste = 'produtor@fazenda.com';
const senhaDeTeste = 'senha-de-teste';
const usuarioDeTeste = Usuario(
  id: 1,
  nome: 'Produtor Teste',
  email: emailDeTeste,
);

/// Token no formato JWT (cabeçalho.conteúdo.assinatura) que vence em
/// [expiraEm] (padrão: daqui a 7 dias).
String tokenDeTeste({DateTime? expiraEm}) {
  String parte(Map<String, Object?> json) =>
      base64Url.encode(utf8.encode(jsonEncode(json))).replaceAll('=', '');
  final exp =
      (expiraEm ?? DateTime.now().add(const Duration(days: 7)))
          .millisecondsSinceEpoch ~/
      1000;
  return '${parte({'alg': 'HS256', 'typ': 'JWT'})}.'
      '${parte({'sub': '1', 'nome': usuarioDeTeste.nome, 'exp': exp})}.'
      'assinatura-falsa';
}

/// Servidor simulado com a rota de login e rotas protegidas (`/talhoes` e
/// `/registros`, que respondem listas vazias).
class LoginFalso {
  /// Token devolvido no login e aceito nas rotas protegidas.
  final String token = tokenDeTeste();

  /// `true` faz o servidor recusar qualquer token (sessão expirada).
  bool recusarToken = false;

  /// `true` simula o servidor desligado.
  bool foraDoAr = false;

  final pedidos = <http.Request>[];

  PlotterApi criarApi() =>
      PlotterApi(baseUrl: 'http://api.teste', client: MockClient(responder));

  Future<http.Response> responder(http.Request req) async {
    if (foraDoAr) throw http.ClientException('Connection refused', req.url);
    pedidos.add(req);

    if (req.method == 'POST' && req.url.path == '/auth/login') {
      final corpo = jsonDecode(req.body) as Map<String, Object?>;
      if (corpo['email'] != emailDeTeste || corpo['senha'] != senhaDeTeste) {
        return json({'erro': 'E-mail ou senha incorretos.'}, 401);
      }
      return json({
        'token': token,
        'expiraEm': DateTime.now().toIso8601String(),
        'usuario': usuarioDeTeste.toJson(),
      });
    }

    // Criação de conta: o e-mail de teste já está em uso.
    if (req.method == 'POST' && req.url.path == '/auth/cadastro') {
      final corpo = jsonDecode(req.body) as Map<String, Object?>;
      if (corpo['email'] == emailDeTeste) {
        return json({
          'erro': 'Já existe uma conta com este e-mail.',
          'campos': {'email': 'Já existe uma conta com este e-mail.'},
        }, 409);
      }
      return json({
        'token': token,
        'expiraEm': DateTime.now().toIso8601String(),
        'usuario': {'id': 2, 'nome': corpo['nome'], 'email': corpo['email']},
      }, 201);
    }

    final autorizado = req.headers['Authorization'] == 'Bearer $token';
    if (recusarToken || !autorizado) {
      return json({'erro': 'Sua sessão expirou. Entre novamente.'}, 401);
    }
    if (req.method == 'GET' &&
        (req.url.path == '/talhoes' ||
            req.url.path == '/registros' ||
            req.url.path == '/insumos' ||
            req.url.path == '/responsaveis')) {
      return json([]);
    }
    return json({'erro': 'Rota não existe.'}, 404);
  }

  static http.Response json(Object? dados, [int status = 200]) =>
      http.Response.bytes(
        utf8.encode(jsonEncode(dados)),
        status,
        headers: {'content-type': 'application/json; charset=utf-8'},
      );
}
