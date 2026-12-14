import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'package:plotter/app/app_routes.dart';
import 'package:plotter/core/dados/plotter_crud.dart';
import 'package:plotter/core/dados/preferencias.dart';
import 'package:plotter/core/ui/app_theme.dart';
import 'package:plotter/features/autenticacao/sessao.dart';
import 'package:plotter/features/clima/clima_repositorio.dart';
import 'package:plotter/features/clima/localizacao.dart';
import 'package:plotter/features/lembretes/lembretes.dart';

/// O aplicativo: estados globais, tema, idioma e navegação.
///
/// Recebe os objetos já criados pelo `main.dart` (ou pelos testes, que
/// passam versões em memória). Observa a [Sessao]: quando ela termina (o
/// usuário saiu ou o servidor recusou o token), qualquer que seja a tela
/// aberta, o app volta para o login.
class PlotterApp extends StatefulWidget {
  final PlotterCrud crud;
  final Preferencias preferencias;
  final Lembretes lembretes;
  final Sessao sessao;

  /// Localização do aparelho, para o clima. Os testes passam um falso; sem
  /// ele, usa o recurso nativo.
  final Localizador? localizador;

  const PlotterApp({
    super.key,
    required this.crud,
    required this.preferencias,
    required this.lembretes,
    required this.sessao,
    this.localizador,
  });

  @override
  State<PlotterApp> createState() => _PlotterAppState();
}

class _PlotterAppState extends State<PlotterApp> {
  final _navegador = GlobalKey<NavigatorState>();
  late final _clima = ClimaRepositorio(
    widget.crud,
    localizador: widget.localizador,
  );

  /// Situação da sessão vista na última notificação. Lida já no initState:
  /// com o app aberto por uma sessão salva, a primeira notificação pode ser
  /// justamente a saída, e é preciso saber que antes havia alguém conectado.
  bool _autenticada = false;

  @override
  void initState() {
    super.initState();
    _autenticada = widget.sessao.autenticada;
    widget.sessao.addListener(_aoMudarSessao);
  }

  @override
  void dispose() {
    widget.sessao.removeListener(_aoMudarSessao);
    super.dispose();
  }

  void _aoMudarSessao() {
    final autenticada = widget.sessao.autenticada;
    if (_autenticada && !autenticada) {
      // Limpa toda a pilha: "voltar" não pode levar a uma tela da sessão
      // encerrada.
      _navegador.currentState?.pushNamedAndRemoveUntil(
        AppRoutes.login,
        (_) => false,
      );
    }
    _autenticada = autenticada;
  }

  @override
  Widget build(BuildContext context) {
    // Estado global: os escopos ficam acima do MaterialApp, então todas as
    // rotas, inclusive as empilhadas, enxergam os mesmos objetos. Cada tela
    // que lê um deles com `of` é reconstruída quando ele muda.
    //   * SessaoScope        → quem está conectado (Etapa 8)
    //   * PlotterCrudScope   → talhões, registros e status do servidor
    //   * PreferenciasScope  → lembretes ligados, economia de dados e avisos lidos
    //   * LembretesScope     → situação das notificações do sistema
    //   * ClimaScope         → previsão do tempo (Etapa 6, separada na Etapa 8)
    return SessaoScope(
      sessao: widget.sessao,
      child: PlotterCrudScope(
        crud: widget.crud,
        child: PreferenciasScope(
          preferencias: widget.preferencias,
          child: LembretesScope(
            lembretes: widget.lembretes,
            child: ClimaScope(clima: _clima, child: _app()),
          ),
        ),
      ),
    );
  }

  Widget _app() {
    return MaterialApp(
      title: 'Plotter',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.theme,
      navigatorKey: _navegador,

      // Toda a navegação é feita por rotas nomeadas, declaradas em um único
      // arquivo (lib/app/app_routes.dart). Com sessão salva, o app abre
      // direto no início; sem ela, no login.
      initialRoute: widget.sessao.autenticada
          ? AppRoutes.home
          : AppRoutes.login,
      // Abre só a rota inicial (sem empilhar o login embaixo do início).
      onGenerateInitialRoutes: (rota) => [
        AppRoutes.onGenerateRoute(RouteSettings(name: rota)) ??
            AppRoutes.onUnknownRoute(RouteSettings(name: rota)),
      ],
      onGenerateRoute: AppRoutes.onGenerateRoute,
      onUnknownRoute: AppRoutes.onUnknownRoute,

      // Localização em português: rótulos padrão do Material (inclusive o
      // "Voltar" lido pelos leitores de tela e o seletor de datas) passam a
      // ser anunciados no idioma do usuário.
      locale: const Locale('pt', 'BR'),
      supportedLocales: const [Locale('pt', 'BR')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],

      builder: (context, child) {
        final mediaQuery = MediaQuery.of(context);
        return MediaQuery(
          // A aplicação respeita o tamanho de fonte definido no sistema
          // (recurso essencial de acessibilidade), limitado a 1,8× para que
          // nenhuma tela quebre em ampliações extremas.
          data: mediaQuery.copyWith(
            textScaler: mediaQuery.textScaler.clamp(
              minScaleFactor: 1.0,
              maxScaleFactor: 1.8,
            ),
          ),
          child: child!,
        );
      },
    );
  }
}

/// Tela exibida quando o app não pode funcionar: banco local inacessível ou
/// endereço do servidor inseguro. Em vez de fechar sem explicação, mostra o
/// motivo.
class TelaDeFalha extends StatelessWidget {
  final String mensagem;

  const TelaDeFalha({super.key, required this.mensagem});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Plotter',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.theme,
      home: Scaffold(
        body: SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                mensagem,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 17),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
