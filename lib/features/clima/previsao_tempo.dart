/// Previsão do tempo do local onde o usuário está (Etapa 6).
///
/// Vem da rota `GET /clima/previsao?lat=..&lon=..` do backend, que consulta o
/// serviço externo OpenWeatherMap e devolve um resumo do tempo por dia. Não é
/// gravada no banco local: é um dado que envelhece rápido e só faz sentido
/// consultado na hora.
class PrevisaoTempo {
  /// Serviço de origem dos dados ("OpenWeatherMap").
  final String fonte;

  /// Localidade mais próxima da localização do aparelho.
  final String local;

  /// Momento em que o servidor obteve a previsão do serviço externo.
  final DateTime atualizadoEm;

  /// Até 5 dias, do mais próximo para o mais distante.
  final List<PrevisaoDia> dias;

  const PrevisaoTempo({
    required this.fonte,
    required this.local,
    required this.atualizadoEm,
    required this.dias,
  });

  /// Previsão para a [data] escolhida, ou `null` se ela estiver fora dos
  /// dias cobertos pelo serviço.
  PrevisaoDia? doDia(DateTime data) {
    for (final dia in dias) {
      if (dia.data.year == data.year &&
          dia.data.month == data.month &&
          dia.data.day == data.day) {
        return dia;
      }
    }
    return null;
  }

  factory PrevisaoTempo.fromJson(Map<String, Object?> json) => PrevisaoTempo(
    fonte: json['fonte'] as String,
    local: json['local'] as String,
    atualizadoEm: DateTime.parse(json['atualizadoEm'] as String).toLocal(),
    dias: (json['dias'] as List<Object?>)
        .cast<Map<String, Object?>>()
        .map(PrevisaoDia.fromJson)
        .toList(growable: false),
  );
}

/// Resumo de um dia da previsão.
class PrevisaoDia {
  final DateTime data;
  final String descricao;

  /// Código do ícone do OpenWeatherMap (ex.: "10d"), convertido em um ícone
  /// do próprio app pelo cartão de previsão.
  final String icone;
  final double tempMin;
  final double tempMax;
  final int umidade;
  final double ventoKmh;
  final int probChuva;
  final double chuvaMm;

  const PrevisaoDia({
    required this.data,
    required this.descricao,
    required this.icone,
    required this.tempMin,
    required this.tempMax,
    required this.umidade,
    required this.ventoKmh,
    required this.probChuva,
    required this.chuvaMm,
  });

  factory PrevisaoDia.fromJson(Map<String, Object?> json) {
    return PrevisaoDia(
      // A data chega como "aaaa-mm-dd", no fuso do local consultado.
      data: DateTime.parse(json['data'] as String),
      descricao: json['descricao'] as String,
      icone: json['icone'] as String,
      tempMin: (json['tempMin'] as num).toDouble(),
      tempMax: (json['tempMax'] as num).toDouble(),
      umidade: (json['umidade'] as num).round(),
      ventoKmh: (json['ventoKmh'] as num).toDouble(),
      probChuva: (json['probChuva'] as num).round(),
      chuvaMm: (json['chuvaMm'] as num).toDouble(),
    );
  }

  /// "18–29 °C"
  String get faixaTemperatura => '${tempMin.round()}–${tempMax.round()} °C';

  /// "Chuva 80% (3,2 mm) · Vento 14 km/h"
  String get resumoChuvaVento {
    final chuva = chuvaMm > 0
        ? 'Chuva $probChuva% (${chuvaMm.toStringAsFixed(1).replaceAll('.', ',')} mm)'
        : 'Chuva $probChuva%';
    return '$chuva · Vento ${ventoKmh.round()} km/h';
  }
}
