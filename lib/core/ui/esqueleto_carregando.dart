import 'package:flutter/material.dart';

import 'package:plotter/core/ui/app_theme.dart';

/// "Esqueleto" de uma lista ainda carregando (skeleton screen, Aulas 10 e
/// 17).
///
/// Enquanto os dados chegam do servidor, mostra o formato dos cartões em
/// blocos cinzas, em vez de uma lista vazia que diria "nenhum talhão". Assim
/// o usuário entende que algo está chegando e já sabe onde vai aparecer.
///
/// Os blocos são estáticos (sem animação), o que respeita quem desativa
/// animações no sistema. Para o leitor de tela, o esqueleto inteiro é lido
/// como uma única mensagem: [descricao].
class EsqueletoCarregando extends StatelessWidget {
  final String descricao;
  final int quantidade;

  const EsqueletoCarregando({
    super.key,
    required this.descricao,
    this.quantidade = 3,
  });

  @override
  Widget build(BuildContext context) {
    final bloco = AppTheme.outline.withValues(alpha: 0.6);
    Widget linha(double fracao) => FractionallySizedBox(
      widthFactor: fracao,
      child: Container(
        height: 14,
        decoration: BoxDecoration(
          color: bloco,
          borderRadius: BorderRadius.circular(6),
        ),
      ),
    );

    return Semantics(
      label: descricao,
      liveRegion: true,
      child: ExcludeSemantics(
        child: Column(
          children: [
            for (var i = 0; i < quantidade; i++)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      linha(0.7),
                      const SizedBox(height: 10),
                      linha(0.45),
                      const SizedBox(height: 10),
                      linha(0.85),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
