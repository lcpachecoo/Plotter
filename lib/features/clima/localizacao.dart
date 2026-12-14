import 'package:geolocator/geolocator.dart';

/// Resultado do pedido de localização do aparelho, usado para mostrar o
/// clima de onde o usuário está.
sealed class ResultadoLocalizacao {
  const ResultadoLocalizacao();
}

/// Permissão concedida e posição obtida.
class LocalizacaoObtida extends ResultadoLocalizacao {
  final double latitude;
  final double longitude;
  const LocalizacaoObtida(this.latitude, this.longitude);
}

/// O usuário recusou a permissão. Com [permanente], o sistema não mostra
/// mais o pedido: só dá para liberar nos ajustes do aparelho.
class LocalizacaoNegada extends ResultadoLocalizacao {
  final bool permanente;
  const LocalizacaoNegada({this.permanente = false});
}

/// O GPS (serviço de localização) do aparelho está desligado.
class LocalizacaoDesligada extends ResultadoLocalizacao {
  const LocalizacaoDesligada();
}

/// Não foi possível obter a posição (sem sinal, tempo esgotado, plataforma
/// sem suporte...).
class LocalizacaoIndisponivel extends ResultadoLocalizacao {
  const LocalizacaoIndisponivel();
}

/// Pede a permissão e lê a posição do aparelho. É uma interface para que os
/// testes usem um localizador falso, sem o recurso nativo.
abstract class Localizador {
  /// Pede a permissão (se ainda não foi dada) e devolve a posição.
  Future<ResultadoLocalizacao> obter();

  /// Abre os ajustes do app (permissão negada de vez) ou da localização
  /// (GPS desligado).
  Future<void> abrirAjustes(ResultadoLocalizacao motivo);
}

/// Localizador real, pelo pacote `geolocator`.
class LocalizadorDoAparelho implements Localizador {
  /// Precisão baixa (~1 km) basta para o clima: é mais rápida, gasta menos
  /// bateria e expõe menos a posição exata de quem usa o app.
  static const _ajustes = LocationSettings(
    accuracy: LocationAccuracy.low,
    timeLimit: Duration(seconds: 20),
  );

  @override
  Future<ResultadoLocalizacao> obter() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        return const LocalizacaoDesligada();
      }

      var permissao = await Geolocator.checkPermission();
      if (permissao == LocationPermission.denied) {
        permissao = await Geolocator.requestPermission();
      }
      switch (permissao) {
        case LocationPermission.denied:
          return const LocalizacaoNegada();
        case LocationPermission.deniedForever:
          return const LocalizacaoNegada(permanente: true);
        case LocationPermission.unableToDetermine:
          return const LocalizacaoIndisponivel();
        case LocationPermission.whileInUse:
        case LocationPermission.always:
          break;
      }

      final posicao = await Geolocator.getCurrentPosition(
        locationSettings: _ajustes,
      );
      return LocalizacaoObtida(posicao.latitude, posicao.longitude);
    } catch (_) {
      // Sem sinal, tempo esgotado ou plataforma sem o recurso: o restante do
      // app continua funcionando, só o clima fica sem localização.
      return const LocalizacaoIndisponivel();
    }
  }

  @override
  Future<void> abrirAjustes(ResultadoLocalizacao motivo) async {
    try {
      if (motivo is LocalizacaoDesligada) {
        await Geolocator.openLocationSettings();
      } else {
        await Geolocator.openAppSettings();
      }
    } catch (_) {
      // Sem a tela de ajustes na plataforma: não há o que fazer.
    }
  }
}
