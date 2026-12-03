import 'package:flutter/widgets.dart';

import 'package:plotter/core/ui/app_feedback.dart';
import 'package:plotter/features/autenticacao/sessao.dart';

/// Ação "Sair da conta", usada no menu do Dashboard e em Ajustes.
///
/// Antes da Etapa 8 este código estava copiado nas duas telas. Agora as duas
/// chamam esta função; quem leva o usuário de volta ao login é o
/// `PlotterApp`, que observa a [Sessao].
Future<void> sairDaConta(BuildContext context) async {
  final confirmado = await AppFeedback.confirmar(
    context,
    titulo: 'Sair da conta?',
    mensagem:
        'O acesso salvo e os dados guardados neste aparelho serão '
        'apagados. Para entrar de novo será preciso conexão com o servidor.',
    confirmarLabel: 'Sair',
    destrutivo: true,
  );
  if (!confirmado || !context.mounted) return;
  await SessaoScope.read(context).sair();
}
