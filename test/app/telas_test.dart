import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plotter/app/home_shell.dart';
import 'package:plotter/app/plotter_app.dart';
import 'package:plotter/core/dados/plotter_crud.dart';
import 'package:plotter/core/dados/preferencias.dart';
import 'package:plotter/core/modelos/talhao.dart';
import 'package:plotter/core/ui/esqueleto_carregando.dart';
import 'package:plotter/features/ajustes/ajuda_screen.dart';
import 'package:plotter/features/autenticacao/cofre_seguro.dart';
import 'package:plotter/features/autenticacao/login_screen.dart';
import 'package:plotter/features/autenticacao/sessao.dart';
import 'package:plotter/features/lembretes/lembretes.dart';
import 'package:plotter/features/registros/novo_registro_screen.dart';
import 'package:plotter/features/registros/registro_tile.dart';
import 'package:plotter/features/talhoes/talhao_card.dart';
import 'package:plotter/features/talhoes/talhao_detail_screen.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../apoio/app_de_teste.dart';
import '../apoio/canal_notificacoes_falso.dart';
import '../apoio/login_falso.dart';

/// Testes de widgets das telas e da navegação (fluxos do usuário),
/// complementando `plotter_app_test.dart`. O app começa já conectado.
void main() {
  late AppDeTeste app;

  setUp(() async => app = await AppDeTeste.criar());
  tearDown(() => app.fechar());

  group('Dashboard', () {
    testWidgets('o painel de status filtra a lista e "Limpar" desfaz', (
      tester,
    ) async {
      usarTela(tester);
      await app.abrirConectado(tester);
      final pendentes = app.crud.talhoes.where(
        (t) => t.status == TalhaoStatus.pendente,
      );

      // Act: toca no indicador de pendentes.
      await tester.tap(find.text('Talhões pendentes'));
      await tester.pumpAndSettle();

      // Assert
      expect(find.text('Filtrando por: Pendente'), findsOneWidget);
      expect(find.byType(TalhaoCard), findsNWidgets(pendentes.length));

      await tester.tap(find.text('Limpar'));
      await tester.pumpAndSettle();
      expect(find.byType(TalhaoCard), findsNWidgets(app.crud.talhoes.length));
    });

    testWidgets(
      'enquanto os dados chegam do servidor mostra o esqueleto, não "vazio"',
      (tester) async {
        usarTela(tester);
        // Arrange: app ligado a um servidor (simulado), com a cópia local
        // vazia, como logo depois do login.
        final (crud, _) = await _abrirLigadoAoServidor(tester);

        // Assert: carregando...
        expect(find.byType(EsqueletoCarregando), findsOneWidget);
        expect(find.textContaining('Nenhum talhão cadastrado'), findsNothing);

        // ...e, quando o servidor responde, o estado real aparece.
        await crud.sincronizar();
        await tester.pumpAndSettle();
        expect(find.byType(EsqueletoCarregando), findsNothing);
        expect(find.textContaining('Nenhum talhão cadastrado'), findsOneWidget);
      },
    );

    testWidgets('o menu leva à Ajuda, que explica a navegação', (tester) async {
      usarTela(tester);
      await app.abrirConectado(tester);

      await tester.tap(find.byTooltip('Mais opções'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ajuda e acessibilidade'));
      await tester.pumpAndSettle();

      expect(find.byType(AjudaScreen), findsOneWidget);
      expect(find.text('Como navegar'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Recursos de acessibilidade'),
        300,
      );
      expect(find.text('Recursos de acessibilidade'), findsOneWidget);
    });
  });

  group('Registros', () {
    testWidgets('novo registro pelo detalhe do talhão é gravado', (
      tester,
    ) async {
      usarTela(tester);
      await app.abrirConectado(tester);
      final talhao = app.crud.talhoes.first;
      final antes = app.crud.registrosDoTalhao(talhao.id!).length;

      await tester.tap(find.byType(TalhaoCard).first);
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(find.text('Novo registro'), 300);
      await tester.tap(find.text('Novo registro'));
      await tester.pumpAndSettle();
      expect(find.byType(NovoRegistroScreen), findsOneWidget);

      await tester.enterText(
        find.widgetWithText(TextFormField, 'Insumo aplicado *'),
        'Fungicida X',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Quantidade / dose *'),
        '1 L/ha',
      );
      await tester.ensureVisible(find.text('Toque para escolher'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Toque para escolher'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Confirmar')); // data de hoje

      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Salvar registro'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Salvar registro'));
      await tester.pumpAndSettle();

      expect(find.byType(TalhaoDetailScreen), findsOneWidget);
      expect(find.text('Registro salvo para ${talhao.nome}.'), findsOneWidget);
      expect(app.crud.registrosDoTalhao(talhao.id!), hasLength(antes + 1));
      expect(app.crud.registros.map((r) => r.insumo), contains('Fungicida X'));
    });

    testWidgets('formulário vazio mostra o que falta e não grava', (
      tester,
    ) async {
      usarTela(tester);
      await app.abrirConectado(tester);
      final antes = app.crud.registros.length;

      await tester.tap(find.text('Histórico'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Lançar uma nova aplicação'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Salvar registro'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Salvar registro'));
      await tester.pumpAndSettle();

      expect(
        find.text('Preencha os campos obrigatórios destacados.'),
        findsOneWidget,
      );
      expect(app.crud.registros, hasLength(antes));
    });

    testWidgets('editar registro pelo histórico abre o formulário preenchido', (
      tester,
    ) async {
      usarTela(tester);
      await app.abrirConectado(tester);
      await tester.tap(find.text('Histórico'));
      await tester.pumpAndSettle();

      await tester.tap(
        find.descendant(
          of: find.byType(RegistroTile).first,
          matching: find.byIcon(Icons.more_vert),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Editar registro'));
      await tester.pumpAndSettle();

      expect(find.byType(NovoRegistroScreen), findsOneWidget);
      expect(find.text('Salvar alterações'), findsOneWidget);
    });
  });

  group('Navegação', () {
    testWidgets('em tablet o menu fica na lateral', (tester) async {
      usarTela(tester, largura: 1000);
      await app.abrirConectado(tester);

      expect(find.byType(NavigationRail), findsOneWidget);
      expect(find.byType(NavigationBar), findsNothing);

      await tester.tap(find.text('Relatórios'));
      await tester.pumpAndSettle();
      final menu = tester.widget<NavigationRail>(find.byType(NavigationRail));
      expect(menu.selectedIndex, HomeTab.relatorios.index);
    });

    testWidgets('voltar do aparelho: primeiro volta ao Dashboard, depois '
        'pergunta antes de fechar', (tester) async {
      usarTela(tester);
      await app.abrirConectado(tester);
      await tester.tap(find.text('Histórico'));
      await tester.pumpAndSettle();

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      final barra = tester.widget<NavigationBar>(find.byType(NavigationBar));
      expect(barra.selectedIndex, HomeTab.dashboard.index);

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Fechar o Plotter?'), findsOneWidget);
      await tester.tap(find.text('Continuar no app'));
      await tester.pumpAndSettle();
      expect(find.text('Meus Talhões'), findsOneWidget);
    });

    testWidgets('rota desconhecida mostra uma saída para o início', (
      tester,
    ) async {
      usarTela(tester);
      await app.abrirConectado(tester);

      final contexto = tester.element(find.text('Meus Talhões'));
      Navigator.of(contexto).pushNamed('/nao-existe');
      await tester.pumpAndSettle();
      expect(find.text('Tela não encontrada'), findsOneWidget);

      await tester.tap(find.text('Voltar ao início'));
      await tester.pumpAndSettle();
      expect(find.text('Meus Talhões'), findsOneWidget);
    });
  });

  group('Sessão expirada', () {
    testWidgets('aberto com a sessão salva, "Sair da conta" volta ao login', (
      tester,
    ) async {
      // Arrange: o app abre direto no início, sem passar pelo login.
      usarTela(tester);
      await app.abrirConectado(tester);

      // Act
      await tester.tap(find.byTooltip('Mais opções'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Sair da conta'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Sair'));
      await tester.pumpAndSettle();

      // Assert
      expect(find.byType(LoginScreen), findsOneWidget);
      expect(await CofreSeguro().ler(), isNull);
    });

    testWidgets('"Sincronizar agora" com o token recusado volta ao login', (
      tester,
    ) async {
      usarTela(tester);
      final (_, servidor) = await _abrirLigadoAoServidor(tester);
      await tester.tap(find.text('Ajustes'));
      await tester.pumpAndSettle();

      // Act: o servidor passa a recusar o token (ex.: ele expirou).
      servidor.recusarToken = true;
      await tester.tap(find.text('Sincronizar agora'));
      await tester.pumpAndSettle();

      // Assert: a tela de login aparece com o motivo.
      expect(find.byType(LoginScreen), findsOneWidget);
      expect(find.text(Sessao.avisoSessaoExpirada), findsOneWidget);
      expect(await CofreSeguro().ler(), isNull);
    });
  });

  group('Ajustes', () {
    testWidgets('sincronizar agora e economia de dados dão retorno', (
      tester,
    ) async {
      usarTela(tester);
      await app.abrirConectado(tester);
      await tester.tap(find.text('Ajustes'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Sincronizar agora'));
      await tester.pumpAndSettle();
      expect(find.text('Dados sincronizados com o servidor.'), findsOneWidget);

      await tester.ensureVisible(find.text('Modo economia de dados'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Modo economia de dados'));
      await tester.pumpAndSettle();
      expect(app.preferencias.economiaDados, isTrue);
      expect(find.text('Economia de dados ativada.'), findsOneWidget);
    });
  });
}

/// Abre o app conectado a um servidor simulado ([LoginFalso]), com a cópia
/// local vazia e o mesmo cliente HTTP no `PlotterCrud` e na `Sessao`, como
/// no aparelho de verdade.
Future<(PlotterCrud, LoginFalso)> _abrirLigadoAoServidor(
  WidgetTester tester,
) async {
  FlutterSecureStorage.setMockInitialValues({});
  final servidor = LoginFalso();
  final api = servidor.criarApi();
  // Banco próprio (o `inMemoryDatabasePath` é o mesmo do setUp, que já tem
  // a carga de exemplo). Abrir um arquivo exige o relógio real (runAsync).
  final pasta = Directory.systemTemp.createTempSync('plotter_servidor_');
  addTearDown(() => pasta.deleteSync(recursive: true));
  final crud = (await tester.runAsync(
    () => PlotterCrud.abrir(
      factory: databaseFactoryFfiNoIsolate,
      caminho: '${pasta.path}/plotter.db',
      popularDadosIniciais: false,
      api: api,
    ),
  ))!;
  addTearDown(crud.fechar);
  final sessao = Sessao(api: api, cofre: CofreSeguro(), crud: crud);
  await CofreSeguro().salvar(servidor.token, usuarioDeTeste);
  await sessao.restaurar();
  final preferencias = Preferencias.emMemoria();

  await tester.pumpWidget(
    PlotterApp(
      crud: crud,
      preferencias: preferencias,
      lembretes: Lembretes(
        canal: CanalNotificacoesFalso(),
        crud: crud,
        preferencias: preferencias,
      ),
      sessao: sessao,
    ),
  );
  await tester.pumpAndSettle();
  return (crud, servidor);
}
