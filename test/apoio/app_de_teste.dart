import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/app/plotter_app.dart';
import 'package:plotter/core/dados/plotter_crud.dart';
import 'package:plotter/core/dados/preferencias.dart';
import 'package:plotter/features/autenticacao/cofre_seguro.dart';
import 'package:plotter/features/autenticacao/sessao.dart';
import 'package:plotter/features/lembretes/lembretes.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'canal_notificacoes_falso.dart';
import 'login_falso.dart';

/// Monta o app inteiro para os testes de widgets, com dublês no lugar do
/// mundo externo: SQLite em memória (com a carga de exemplo), servidor de
/// login simulado, cofre seguro em memória e notificações falsas.
class AppDeTeste {
  AppDeTeste._(
    this.crud,
    this.servidor,
    this.sessao,
    this.preferencias,
    this.canal,
    this.lembretes,
  );

  final PlotterCrud crud;
  final LoginFalso servidor;
  final Sessao sessao;
  final Preferencias preferencias;
  final CanalNotificacoesFalso canal;
  final Lembretes lembretes;

  static Future<AppDeTeste> criar() async {
    FlutterSecureStorage.setMockInitialValues({});
    final crud = await PlotterCrud.abrir(
      factory: databaseFactoryFfiNoIsolate,
      caminho: inMemoryDatabasePath,
    );
    final servidor = LoginFalso();
    final sessao = Sessao(
      api: servidor.criarApi(),
      cofre: CofreSeguro(),
      crud: crud,
    );
    final preferencias = Preferencias.emMemoria();
    final canal = CanalNotificacoesFalso();
    final lembretes = Lembretes(
      canal: canal,
      crud: crud,
      preferencias: preferencias,
    );
    return AppDeTeste._(crud, servidor, sessao, preferencias, canal, lembretes);
  }

  Widget get widget => PlotterApp(
    crud: crud,
    preferencias: preferencias,
    lembretes: lembretes,
    sessao: sessao,
  );

  Future<void> fechar() => crud.fechar();

  /// Abre o app já com uma sessão válida, direto no Dashboard.
  Future<void> abrirConectado(WidgetTester tester) async {
    await CofreSeguro().salvar(tokenDeTeste(), usuarioDeTeste);
    await sessao.restaurar();
    await tester.pumpWidget(widget);
    await tester.pumpAndSettle();
  }
}

/// Janela de teste com o tamanho de um celular (barra inferior) ou, com
/// [largura] maior, de um tablet (menu lateral).
void usarTela(
  WidgetTester tester, {
  double largura = 400,
  double altura = 800,
}) {
  tester.view.physicalSize = Size(largura * 3, altura * 3);
  tester.view.devicePixelRatio = 3.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}
