import 'package:flutter/widgets.dart';

import 'package:plotter/core/api/plotter_api.dart';
import 'package:plotter/core/dados/plotter_crud.dart';
import 'package:plotter/features/clima/localizacao.dart';
import 'package:plotter/features/clima/previsao_tempo.dart';

/// Previsão do tempo de onde o usuário está, consultada pelo backend.
///
/// A localização vem do aparelho: a permissão é pedida ao abrir a tela
/// inicial ([solicitarLocalizacao]) e só com ela a previsão é consultada.
/// Mudanças na localização avisam as telas (é um [ChangeNotifier]), que então
/// consultam o clima do novo local.
///
/// A chamada passa pelo `PlotterCrud.chamarServidor` para que uma falha de
/// conexão aqui também apareça como "sem conexão" no app.
///
/// A previsão não é gravada no banco: envelhece rápido. Fica só em memória
/// por [validade], para não consultar de novo ao passar do detalhe do
/// talhão para o formulário de registro.
class ClimaRepositorio extends ChangeNotifier {
  ClimaRepositorio(
    this._crud, {
    Localizador? localizador,
    DateTime Function()? relogio,
  }) : _localizador = localizador ?? LocalizadorDoAparelho(),
       _relogio = relogio ?? DateTime.now;

  static const validade = Duration(minutes: 10);

  final PlotterCrud _crud;
  final Localizador _localizador;
  final DateTime Function() _relogio;

  PrevisaoTempo? _previsao;
  DateTime? _consultadaEm;
  LocalizacaoObtida? _localDaPrevisao;

  ResultadoLocalizacao? _localizacao;
  Future<ResultadoLocalizacao>? _pedido;

  /// Sem servidor (testes da Etapa 4) as telas não mostram a previsão.
  bool get disponivel => _crud.temServidor;

  /// Resultado do último pedido de localização; `null` se ainda não houve.
  ResultadoLocalizacao? get localizacao => _localizacao;

  /// Há um pedido de localização em andamento.
  bool get localizando => _pedido != null;

  /// Pede a permissão de localização (se preciso) e lê a posição. Pedidos
  /// simultâneos aproveitam o mesmo.
  Future<ResultadoLocalizacao> solicitarLocalizacao() {
    final emAndamento = _pedido;
    if (emAndamento != null) return emAndamento;
    final pedido = _localizador.obter().then((resultado) {
      _localizacao = resultado;
      _pedido = null;
      notifyListeners();
      return resultado;
    });
    _pedido = pedido;
    notifyListeners();
    return pedido;
  }

  /// Abre os ajustes do aparelho para liberar a localização.
  Future<void> abrirAjustesDeLocalizacao() async {
    final motivo = _localizacao;
    if (motivo != null) await _localizador.abrirAjustes(motivo);
  }

  /// Previsão do local atual recebida há menos de [validade], ou `null`.
  /// Permite à tela começar já com os dados, sem mostrar o carregamento.
  PrevisaoTempo? get recente {
    final consultadaEm = _consultadaEm;
    if (consultadaEm == null ||
        !_mesmoLocal(_localDaPrevisao, _localizacao) ||
        _relogio().difference(consultadaEm) >= validade) {
      return null;
    }
    return _previsao;
  }

  /// Consulta `GET /clima/previsao?lat=..&lon=..` com a localização atual.
  /// Sem localização, ou com falha, lança [ApiException] com a mensagem
  /// pronta para a tela.
  Future<PrevisaoTempo> previsao() async {
    final guardada = recente;
    if (guardada != null) return guardada;

    final local = _localizacao;
    if (local is! LocalizacaoObtida) {
      throw const ApiException(
        'Permita o acesso à localização para ver o clima de onde você está.',
      );
    }

    final lat = local.latitude.toStringAsFixed(4);
    final lon = local.longitude.toStringAsFixed(4);
    final dados = await _crud.chamarServidor(
      (api) => api.enviar('GET', '/clima/previsao?lat=$lat&lon=$lon'),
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
    _localDaPrevisao = local;
    return previsao;
  }

  static bool _mesmoLocal(LocalizacaoObtida? a, ResultadoLocalizacao? b) =>
      a != null &&
      b is LocalizacaoObtida &&
      a.latitude == b.latitude &&
      a.longitude == b.longitude;
}

/// Disponibiliza o [ClimaRepositorio] para as telas. Quem lê com [of] é
/// reconstruído quando a localização muda.
class ClimaScope extends InheritedNotifier<ClimaRepositorio> {
  const ClimaScope({
    super.key,
    required ClimaRepositorio clima,
    required super.child,
  }) : super(notifier: clima);

  static ClimaRepositorio of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<ClimaScope>();
    assert(scope != null, 'ClimaScope não encontrado na árvore.');
    return scope!.notifier!;
  }

  /// Como [of], sem registrar dependência (para uso em callbacks).
  static ClimaRepositorio read(BuildContext context) {
    final scope = context.getInheritedWidgetOfExactType<ClimaScope>();
    assert(scope != null, 'ClimaScope não encontrado na árvore.');
    return scope!.notifier!;
  }
}
