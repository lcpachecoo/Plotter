import 'package:flutter/material.dart';
import 'package:plotter/app/app_routes.dart';
import 'package:plotter/app/home_shell.dart';
import 'package:plotter/core/dados/plotter_crud.dart';
import 'package:plotter/core/modelos/talhao.dart';
import 'package:plotter/core/ui/app_theme.dart';
import 'package:plotter/core/ui/section_header.dart';
import 'package:plotter/core/ui/stat_tile.dart';
import 'package:plotter/core/ui/status_badge.dart';

/// Tela de Relatórios/Indicadores: visão consolidada da fazenda, voltada
/// ao gerente, com médias e indicadores gerais de manejo.
///
/// Cada linha de "status por talhão" é um atalho para o detalhe do talhão,
/// mantendo a navegação conectada entre as seções. Os indicadores são
/// calculados a partir dos dados gravados no banco local.
class RelatoriosScreen extends StatelessWidget {
  const RelatoriosScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final crud = PlotterCrudScope.of(context);
    final talhoes = crud.talhoes;
    final areaTotal = talhoes.fold<double>(0, (sum, t) => sum + t.areaHa);
    final emDia = talhoes.where((t) => t.status == TalhaoStatus.feito).length;
    final pendentes = talhoes
        .where((t) => t.status == TalhaoStatus.pendente)
        .length;
    final agendados = talhoes
        .where((t) => t.status == TalhaoStatus.agendado)
        .length;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Relatórios'),
        actions: [
          IconButton(
            tooltip: 'Ajuda e acessibilidade',
            onPressed: () => Navigator.of(context).pushNamed(AppRoutes.ajuda),
            icon: const Icon(Icons.help_outline),
          ),
        ],
      ),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final isWide = constraints.maxWidth >= AppBreakpoints.tablet;
          final crossAxisCount = isWide ? 2 : 1;
          final escala = MediaQuery.textScalerOf(context).scale(16) / 16;

          return SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SectionHeader(title: 'Indicadores gerais'),
                const SizedBox(height: 12),
                GridView.count(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  crossAxisCount: crossAxisCount,
                  mainAxisSpacing: 12,
                  crossAxisSpacing: 12,
                  // A altura do cartão cresce junto com a fonte do sistema.
                  mainAxisExtent: 92 * escala,
                  children: [
                    StatTile(
                      label: 'Área total monitorada',
                      value: '${areaTotal.toStringAsFixed(1)} ha',
                      icon: Icons.map_outlined,
                      color: AppTheme.earthBrown,
                    ),
                    StatTile(
                      label: 'Talhões cadastrados',
                      value: '${talhoes.length}',
                      icon: Icons.grid_view_outlined,
                      color: AppTheme.primaryGreen,
                    ),
                    StatTile(
                      label: 'Em dia',
                      value: '$emDia',
                      icon: Icons.check_circle_outline,
                      color: AppTheme.doneGreen,
                    ),
                    StatTile(
                      label: 'Pendentes',
                      value: '$pendentes',
                      icon: Icons.warning_amber_rounded,
                      color: AppTheme.pendingOrange,
                    ),
                    StatTile(
                      label: 'Agendados',
                      value: '$agendados',
                      icon: Icons.schedule,
                      color: AppTheme.scheduledBlue,
                    ),
                    StatTile(
                      label: 'Aplicações registradas',
                      value: '${crud.realizadas.length}',
                      icon: Icons.history,
                      color: AppTheme.darkGreen,
                    ),
                    StatTile(
                      label: 'Aplicações agendadas',
                      value: '${crud.agendadas.length}',
                      icon: Icons.event_outlined,
                      color: AppTheme.scheduledBlue,
                    ),
                  ],
                ),
                const SizedBox(height: 28),
                const SectionHeader(title: 'Distribuição das situações'),
                const SizedBox(height: 12),
                _Barra(
                  rotulo: 'Em dia',
                  quantidade: emDia,
                  total: talhoes.length,
                  cor: AppTheme.doneGreen,
                ),
                const SizedBox(height: 12),
                _Barra(
                  rotulo: 'Pendentes',
                  quantidade: pendentes,
                  total: talhoes.length,
                  cor: AppTheme.pendingOrange,
                ),
                const SizedBox(height: 12),
                _Barra(
                  rotulo: 'Agendados',
                  quantidade: agendados,
                  total: talhoes.length,
                  cor: AppTheme.scheduledBlue,
                ),
                const SizedBox(height: 28),
                SectionHeader(
                  title: 'Status por talhão',
                  actionLabel: 'Ver talhões',
                  actionIcon: Icons.dashboard_outlined,
                  onAction: () =>
                      HomeShellScope.maybeOf(context)
                          ?.irPara(HomeTab.dashboard),
                ),
                const SizedBox(height: 12),
                ...talhoes.map(
                  (talhao) => Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Card(
                      child: ListTile(
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 8,
                        ),
                        title: Text(
                          talhao.nome,
                          overflow: TextOverflow.ellipsis,
                        ),
                        subtitle: Text(
                          '${talhao.cultura} · ${talhao.areaHa.toStringAsFixed(1)} ha',
                        ),
                        trailing: StatusBadge(status: talhao.status),
                        onTap: () => AppRoutes.abrirTalhao(context, talhao),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

/// Barra de proporção com rótulo e valor sempre visíveis em texto: o
/// gráfico complementa a informação, mas nunca é a única forma de lê-la.
class _Barra extends StatelessWidget {
  final String rotulo;
  final int quantidade;
  final int total;
  final Color cor;

  const _Barra({
    required this.rotulo,
    required this.quantidade,
    required this.total,
    required this.cor,
  });

  @override
  Widget build(BuildContext context) {
    final proporcao = total == 0 ? 0.0 : quantidade / total;
    final percentual = (proporcao * 100).round();

    return MergeSemantics(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  rotulo,
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              ),
              Text(
                '$quantidade de $total ($percentual%)',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
          const SizedBox(height: 6),
          // O valor já é descrito no texto acima; o indicador em si não
          // precisa ser lido outra vez pelo leitor de tela. (Etapa 8: antes
          // ele anunciava "25 por cento", e o Flutter exige um número nesse
          // campo, o que gerava erro com o leitor de tela ligado.)
          ExcludeSemantics(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: LinearProgressIndicator(
                value: proporcao,
                minHeight: 12,
                backgroundColor: AppTheme.outline.withValues(alpha: 0.5),
                color: cor,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
