import 'package:flutter/material.dart';
import 'package:plotter/app/app_routes.dart';
import 'package:plotter/app/home_shell.dart';
import 'package:plotter/core/api/plotter_api.dart';
import 'package:plotter/core/dados/plotter_crud.dart';
import 'package:plotter/core/dados/preferencias.dart';
import 'package:plotter/core/ui/app_feedback.dart';
import 'package:plotter/core/ui/app_theme.dart';
import 'package:plotter/core/ui/esqueleto_carregando.dart';
import 'package:plotter/core/ui/section_header.dart';
import 'package:plotter/features/autenticacao/sair_da_conta.dart';
import 'package:plotter/features/clima/clima_repositorio.dart';
import 'package:plotter/features/clima/localizacao.dart';
import 'package:plotter/features/talhoes/talhao_card.dart';

/// Tela Dashboard (Home): visão geral dos talhões ativos da fazenda.
///
/// É o centro do fluxo de navegação: daqui o usuário abre o detalhe de um
/// talhão, cadastra um novo talhão, abre as notificações, usa o menu de mais
/// opções da barra superior e salta para o Histórico.
class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  @override
  void initState() {
    super.initState();
    // Ao abrir a tela inicial, pede a permissão de localização: só com ela o
    // app mostra o clima de onde o usuário está. Depois do primeiro quadro,
    // para o pedido do sistema aparecer sobre a tela já desenhada.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final clima = ClimaScope.read(context);
      if (clima.disponivel && clima.localizacao is! LocalizacaoObtida) {
        clima.solicitarLocalizacao();
      }
    });
  }

  Future<void> _novoTalhao() async {
    // A tela de cadastro devolve `true` quando algo foi salvo: o retorno da
    // navegação é o gatilho do feedback, e não um aviso solto.
    final salvou = await Navigator.of(context)
        .pushNamed<Object?>(AppRoutes.talhaoFormulario);

    if (!mounted || salvou != true) return;
    AppFeedback.sucesso(context, 'Talhão cadastrado com sucesso.');
  }

  /// "Puxar para atualizar": busca no servidor os talhões e registros mais
  /// recentes. Sem conexão, a lista continua mostrando a cópia local.
  Future<void> _atualizar() async {
    try {
      await PlotterCrudScope.read(context).sincronizar();
      if (!mounted) return;
      AppFeedback.informacao(context, 'Lista de talhões atualizada.');
    } catch (erro) {
      if (!mounted) return;
      AppFeedback.erro(
        context,
        mensagemDeErro(erro, 'Não foi possível atualizar a lista de talhões.'),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    // `of` registra esta tela como dependente dos dados: qualquer gravação
    // (cadastro, edição, exclusão) reconstrói o Dashboard automaticamente.
    final crud = PlotterCrudScope.of(context);
    final todos = crud.talhoes;
    // Estado global (Etapa 7): o contador junta os avisos derivados dos dados
    // com o que o usuário já leu na tela de Notificações.
    final naoLidas = PreferenciasScope.of(context).naoLidos(crud.avisos);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Meus Talhões'),
        actions: [
          IconButton(
            icon: Badge(
              isLabelVisible: naoLidas > 0,
              label: Text('$naoLidas'),
              backgroundColor: AppTheme.pendingOrange,
              child: const Icon(Icons.notifications_outlined),
            ),
            tooltip: naoLidas == 0
                ? 'Notificações'
                : 'Notificações ($naoLidas não lidas)',
            onPressed: () =>
                Navigator.of(context).pushNamed(AppRoutes.notificacoes),
          ),
          // Menu de mais opções: agrupa ações secundárias sem poluir a
          // barra superior nem competir com as ações principais.
          PopupMenuButton<String>(
            tooltip: 'Mais opções',
            icon: const Icon(Icons.more_vert),
            onSelected: (valor) {
              switch (valor) {
                case 'ajuda':
                  Navigator.of(context).pushNamed(AppRoutes.ajuda);
                case 'ajustes':
                  HomeShellScope.maybeOf(context)
                      ?.irPara(HomeTab.configuracoes);
                case 'sair':
                  sairDaConta(context);
              }
            },
            itemBuilder: (context) => const [
              PopupMenuItem(
                value: 'ajuda',
                child: ListTile(
                  leading: Icon(Icons.help_outline),
                  title: Text('Ajuda e acessibilidade'),
                ),
              ),
              PopupMenuItem(
                value: 'ajustes',
                child: ListTile(
                  leading: Icon(Icons.settings_outlined),
                  title: Text('Ajustes'),
                ),
              ),
              PopupMenuItem(
                value: 'sair',
                child: ListTile(
                  leading: Icon(Icons.logout, color: AppTheme.dangerRed),
                  title: Text(
                    'Sair da conta',
                    style: TextStyle(color: AppTheme.dangerRed),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
      // Ação principal da tela em botão grande, no canto inferior direito —
      // a área mais fácil de alcançar com o polegar (Lei de Fitts).
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'dashboard_fab',
        onPressed: _novoTalhao,
        icon: const Icon(Icons.add),
        label: const Text('Novo talhão'),
        tooltip: 'Cadastrar um novo talhão',
      ),
      body: RefreshIndicator(
        // Puxar para atualizar dá um retorno imediato de que a ação está em
        // andamento, encerrado por uma mensagem de confirmação.
        onRefresh: _atualizar,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final isWide = constraints.maxWidth >= AppBreakpoints.tablet;
            final crossAxisCount = isWide
                ? (constraints.maxWidth >= AppBreakpoints.desktop ? 3 : 2)
                : 1;
            // A altura do cartão acompanha o tamanho de fonte do sistema,
            // evitando corte de texto quando a fonte está ampliada.
            final escala = MediaQuery.textScalerOf(context).scale(16) / 16;

            return SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (crud.status == StatusServidor.offline) ...[
                    _AvisoOffline(onTentarDeNovo: _atualizar),
                    const SizedBox(height: 24),
                  ],
                  SectionHeader(
                    title: 'Talhões ativos',
                    actionLabel: 'Ver histórico',
                    actionIcon: Icons.history,
                    // Atalho entre seções: troca a aba da casca de navegação
                    // em vez de empilhar mais uma tela.
                    onAction: () =>
                        HomeShellScope.maybeOf(context)
                            ?.irPara(HomeTab.historico),
                  ),
                  const SizedBox(height: 12),
                  // Etapa 8: logo depois do login a cópia local está vazia
                  // e os dados ainda estão chegando do servidor. Em vez de
                  // dizer "nenhum talhão", mostra o esqueleto da lista.
                  if (todos.isEmpty &&
                      crud.status == StatusServidor.verificando)
                    const EsqueletoCarregando(
                      descricao: 'Carregando os talhões do servidor…',
                    )
                  else if (todos.isEmpty)
                    const _ListaVazia()
                  else
                    GridView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: todos.length,
                      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: crossAxisCount,
                        mainAxisExtent: 186 * escala,
                        crossAxisSpacing: 12,
                        mainAxisSpacing: 12,
                      ),
                      itemBuilder: (context, index) {
                        final talhao = todos[index];
                        return TalhaoCard(
                          talhao: talhao,
                          proximaAplicacao: crud.resumoProximaAplicacao(
                            talhao.id!,
                          ),
                          onTap: () => AppRoutes.abrirTalhao(context, talhao),
                        );
                      },
                    ),
                  // Espaço para que o botão flutuante não cubra o último card.
                  const SizedBox(height: 96),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

/// Faixa exibida quando o servidor não respondeu: explica que os dados são
/// os últimos salvos no aparelho e que alterações dependem da conexão.
class _AvisoOffline extends StatelessWidget {
  final Future<void> Function() onTentarDeNovo;

  const _AvisoOffline({required this.onTentarDeNovo});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
      decoration: BoxDecoration(
        color: AppTheme.pendingOrange.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: AppTheme.pendingOrange.withValues(alpha: 0.5),
        ),
      ),
      child: Row(
        children: [
          const ExcludeSemantics(
            child: Icon(
              Icons.cloud_off_outlined,
              color: AppTheme.pendingOrange,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              'Sem conexão com o servidor. Exibindo os dados salvos no '
              'aparelho; para salvar alterações é preciso estar conectado.',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ),
          TextButton(
            onPressed: onTentarDeNovo,
            child: const Text('Tentar de novo'),
          ),
        ],
      ),
    );
  }
}

/// Estado vazio da lista: nenhum talhão gravado ainda.
class _ListaVazia extends StatelessWidget {
  const _ListaVazia();

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            const Icon(
              Icons.search_off,
              size: 48,
              color: AppTheme.textSecondary,
            ),
            const SizedBox(height: 12),
            Text(
              'Nenhum talhão cadastrado ainda. Toque em "Novo talhão" para começar.',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyLarge,
            ),
          ],
        ),
      ),
    );
  }
}
