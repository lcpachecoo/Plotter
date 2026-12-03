import 'package:flutter/widgets.dart';

import 'package:plotter/core/api/plotter_api.dart';
import 'package:plotter/core/dados/plotter_crud.dart';
import 'package:plotter/features/clima/previsao_tempo.dart';

/// Previsão do tempo da fazenda (Etapa 6), consultada pelo backend.
///
/// Até a Etapa 7 esta lógica ficava dentro do `PlotterCrud`, que já cuidava
/// de talhões, registros, sincronização e status da conexão. Na Etapa 8 ela
/// ganhou uma classe só dela (separação de responsabilidades). A chamada
/// passa pelo `PlotterCrud.chamarServidor` para que uma falha de conexão
/// aqui também apareça como "sem conexão" no app.
///
/// A previsão não é gravada no banco: envelhece rápido. Fica só em memória
/// por [validade], para não consultar de novo ao passar do detalhe do
/// talhão para o formulário de registro.
class ClimaRepositorio {
  ClimaRepositorio(this._crud, {DateTime Function()? relogio})
    : _relogio = relogio ?? DateTime.now;

  static const validade = Duration(minutes: 10);

  final PlotterCrud _crud;
  final DateTime Function() _relogio;

  PrevisaoTempo? _previsao;
  DateTime? _consultadaEm;

  /// Sem servidor (testes da Etapa 4) as telas não mostram a previsão.
  bool get disponivel => _crud.temServidor;

  /// Previsão recebida há menos de [validade], ou `null`. Permite à tela
  /// começar já com os dados, sem mostrar o carregamento de novo.
  PrevisaoTempo? get recente {
    final consultadaEm = _consultadaEm;
    if (consultadaEm == null ||
        _relogio().difference(consultadaEm) >= validade) {
      return null;
    }
    return _previsao;
  }

  /// Consulta `GET /clima/previsao`. Falhas chegam como [ApiException] com a
  /// mensagem pronta para a tela.
  Future<PrevisaoTempo> previsao() async {
    final guardada = recente;
    if (guardada != null) return guardada;

    final dados = await _crud.chamarServidor(
      (api) => api.enviar('GET', '/clima/previsao'),
    );
    final PrevisaoTempo previsao;
    try {
      previsao = PrevisaoTempo.fromJson(dados! as Map<String, Object?>);
    } catch (_) {
      // Campo ausente ou de tipo inesperado no JSON.
      throw const ApiException('O servidor enviou uma resposta inválida.');
    }
    _previsao = previsao;
    _consultadaEm = _relogio();
    return previsao;
  }
}

/// Disponibiliza o [ClimaRepositorio] para as telas.
class ClimaScope extends InheritedWidget {
  const ClimaScope({super.key, required this.clima, required super.child});

  final ClimaRepositorio clima;

  static ClimaRepositorio of(BuildContext context) {
    final scope = context.getInheritedWidgetOfExactType<ClimaScope>();
    assert(scope != null, 'ClimaScope não encontrado na árvore.');
    return scope!.clima;
  }

  @override
  bool updateShouldNotify(ClimaScope oldWidget) => clima != oldWidget.clima;
}
