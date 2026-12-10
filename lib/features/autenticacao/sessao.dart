import 'dart:async';

import 'package:flutter/widgets.dart';

import 'package:plotter/core/api/plotter_api.dart';
import 'package:plotter/core/dados/plotter_crud.dart';
import 'package:plotter/core/modelos/usuario.dart';
import 'package:plotter/features/autenticacao/cofre_seguro.dart';
import 'package:plotter/features/autenticacao/token_jwt.dart';

/// Estado global da sessão do usuário (Etapa 8).
///
/// É o único lugar que sabe se alguém está conectado. O ciclo é o da Aula 18:
///
/// 1. [entrar]: o app envia e-mail e senha para `POST /auth/login`;
/// 2. o servidor confere e devolve um token JWT assinado;
/// 3. o token vai para o [CofreSeguro] e para o `PlotterApi`, que o envia
///    em todas as requisições (`Authorization: Bearer ...`);
/// 4. [sair] (ou o servidor recusar o token) apaga tudo e volta ao login.
///
/// Ao abrir o app, [restaurar] recupera a sessão guardada, se o token ainda
/// estiver no prazo, para o usuário não precisar entrar toda vez.
class Sessao extends ChangeNotifier {
  Sessao({
    required this._api,
    required this._cofre,
    this._crud,
    DateTime Function()? relogio,
  }) : _relogio = relogio ?? DateTime.now {
    // Se o servidor recusar o token em qualquer tela, a sessão é encerrada.
    _api?.aoSessaoExpirada = () => sair(aviso: avisoSessaoExpirada);
  }

  static const avisoSessaoExpirada = 'Sua sessão expirou. Entre novamente.';

  final PlotterApi? _api;
  final CofreSeguro _cofre;
  final PlotterCrud? _crud;
  final DateTime Function() _relogio;

  Usuario? _usuario;
  String? _aviso;

  bool get autenticada => _usuario != null;

  /// Quem está conectado (exibido em Ajustes).
  Usuario? get usuario => _usuario;

  /// Recupera a sessão salva no cofre. Token vencido ou malformado é
  /// descartado e a tela de login explica o motivo.
  Future<void> restaurar() async {
    final salva = await _cofre.ler();
    if (salva == null) return;

    final expiraEm = expiracaoDoJwt(salva.token);
    if (expiraEm == null || !expiraEm.isAfter(_relogio())) {
      // Mesma limpeza da saída: ninguém está conectado, então os dados da
      // fazenda também não ficam no aparelho.
      await _cofre.apagar();
      await _crud?.limparCopiaLocal();
      _aviso = avisoSessaoExpirada;
      return;
    }
    _api?.usarToken(salva.token);
    _usuario = salva.usuario;
    notifyListeners();
  }

  /// Faz o login. Credenciais erradas, servidor fora do ar e muitas
  /// tentativas chegam como [ApiException], com a mensagem para a tela.
  Future<void> entrar(String email, String senha) =>
      _iniciar((api) => api.entrar(email.trim(), senha));

  /// Cria uma conta e já entra com ela. E-mail repetido ou senha curta
  /// chegam como [ApiException], com o motivo de cada campo.
  Future<void> cadastrar(String nome, String email, String senha) =>
      _iniciar((api) => api.cadastrar(nome.trim(), email.trim(), senha));

  /// Parte comum do login e do cadastro: guarda o token recebido e baixa os
  /// dados da fazenda.
  Future<void> _iniciar(
    Future<RespostaLogin> Function(PlotterApi api) pedido,
  ) async {
    final api = _api;
    if (api == null) {
      throw const ApiException('Nenhum servidor configurado para o login.');
    }
    final resposta = await pedido(api);
    api.usarToken(resposta.token);
    try {
      await _cofre.salvar(resposta.token, resposta.usuario);
    } catch (erro) {
      // Sem o cofre a sessão vale só até fechar o app.
      debugPrint('Sessão não pôde ser salva (${erro.runtimeType}).');
    }
    _usuario = resposta.usuario;
    _aviso = null;
    notifyListeners();

    // Baixa os dados da fazenda sem segurar a tela: o Dashboard mostra o
    // progresso e avisa se não houver conexão.
    unawaited(_crud?.sincronizar().catchError((Object _) {}));
  }

  /// Encerra a sessão: tira o token do cliente HTTP, apaga o cofre e a cópia
  /// local dos dados. [aviso] é exibido na tela de login.
  Future<void> sair({String? aviso}) async {
    if (!autenticada) return;
    _api?.usarToken(null);
    _usuario = null;
    _aviso = aviso;
    try {
      await _cofre.apagar();
      await _crud?.limparCopiaLocal();
    } catch (erro) {
      // A limpeza é feita do melhor jeito possível; mesmo que ela falhe, o
      // token já saiu da memória e o app precisa voltar ao login.
      debugPrint('Falha ao limpar os dados da sessão (${erro.runtimeType}).');
    } finally {
      notifyListeners();
    }
  }

  /// Mensagem a exibir na tela de login (ex.: sessão expirada), entregue uma
  /// única vez.
  String? consumirAviso() {
    final aviso = _aviso;
    _aviso = null;
    return aviso;
  }
}

/// Disponibiliza a [Sessao] para toda a árvore de widgets, no mesmo padrão
/// dos outros estados globais: [of] reconstrói quando muda; [read] só lê.
class SessaoScope extends InheritedNotifier<Sessao> {
  const SessaoScope({super.key, required Sessao sessao, required super.child})
    : super(notifier: sessao);

  static Sessao of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<SessaoScope>();
    assert(scope != null, 'SessaoScope não encontrado na árvore.');
    return scope!.notifier!;
  }

  static Sessao read(BuildContext context) {
    final scope = context.getInheritedWidgetOfExactType<SessaoScope>();
    assert(scope != null, 'SessaoScope não encontrado na árvore.');
    return scope!.notifier!;
  }
}
