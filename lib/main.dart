import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'package:plotter/app/plotter_app.dart';
import 'package:plotter/core/api/endereco_api.dart';
import 'package:plotter/core/api/plotter_api.dart';
import 'package:plotter/core/dados/plotter_crud.dart';
import 'package:plotter/core/dados/preferencias.dart';
import 'package:plotter/features/autenticacao/cofre_seguro.dart';
import 'package:plotter/features/autenticacao/sessao.dart';
import 'package:plotter/features/lembretes/lembretes.dart';
import 'package:plotter/features/lembretes/notificacoes_locais.dart';

/// Ponto de entrada: cria os objetos do app na ordem certa e abre a primeira
/// tela. A interface em si fica em `app/plotter_app.dart`.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Etapa 8: o endereço do servidor vem da compilação e precisa ser HTTPS
  // (HTTP só em desenvolvimento, para localhost/emulador).
  final String endereco;
  try {
    endereco = EnderecoApi.validar(
      EnderecoApi.definidoNaCompilacao,
      producao: kReleaseMode,
    );
  } on EnderecoInseguroException catch (erro) {
    runApp(TelaDeFalha(mensagem: erro.mensagem));
    return;
  }

  final api = PlotterApi(baseUrl: endereco);
  final PlotterCrud crud;
  try {
    // O banco precisa ser aberto antes da primeira tela: assim os dados
    // gravados em execuções anteriores já estão carregados quando o app
    // abre. Desde a Etapa 5 os dados vêm do backend, por isso o banco local
    // nasce vazio (a carga de exemplo fica no servidor: `npm run seed`).
    crud = await PlotterCrud.abrir(api: api, popularDadosIniciais: false);
  } catch (_) {
    runApp(
      const TelaDeFalha(
        mensagem:
            'Não foi possível abrir os dados salvos no aparelho. '
            'Feche o Plotter e abra-o novamente. Se o problema continuar, '
            'verifique se há espaço livre no armazenamento.',
      ),
    );
    return;
  }

  // Etapa 8: recupera a sessão guardada no cofre seguro, se ainda valer.
  final sessao = Sessao(api: api, cofre: CofreSeguro(), crud: crud);
  await sessao.restaurar();

  // Etapa 7: preferências (gravadas no aparelho) e lembretes de aplicações
  // pelas notificações do sistema.
  final preferencias = await Preferencias.carregar();
  final lembretes = Lembretes(
    canal: NotificacoesLocais(),
    crud: crud,
    preferencias: preferencias,
  );

  runApp(
    PlotterApp(
      crud: crud,
      preferencias: preferencias,
      lembretes: lembretes,
      sessao: sessao,
    ),
  );

  // O recurso nativo é preparado depois que a primeira tela já apareceu.
  // Se o aparelho não oferecer notificações, os lembretes ficam
  // "indisponíveis" e o resto do app funciona normalmente.
  unawaited(lembretes.iniciar());

  // Com sessão válida, baixa os dados mais recentes sem segurar a abertura
  // do app: enquanto isso (ou sem conexão) as telas mostram a cópia local.
  if (sessao.autenticada) {
    unawaited(crud.sincronizar().catchError((Object _) {}));
  }
}
