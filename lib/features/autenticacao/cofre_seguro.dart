import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'package:plotter/core/modelos/usuario.dart';

/// Sessão guardada no aparelho: o token JWT e quem está conectado.
class SessaoSalva {
  final String token;
  final Usuario usuario;

  const SessaoSalva({required this.token, required this.usuario});
}

/// "Cofre" do token (Etapa 8 / Aula 18).
///
/// O token é a chave de acesso à API: se for roubado, o invasor entra como o
/// usuário. Por isso ele NÃO vai para o `shared_preferences` nem para o
/// SQLite (gravados em texto aberto), e sim para o `flutter_secure_storage`,
/// que usa o cofre do próprio sistema:
///
/// * **Android:** os dados são criptografados com AES-GCM e a chave fica no
///   Android Keystore (hardware), fora do alcance do app e de backups;
/// * **iOS:** Keychain, acessível só neste aparelho depois do primeiro
///   desbloqueio (`first_unlock_this_device`), sem ir para backups.
///
/// A senha do usuário nunca é guardada: só o token, que expira sozinho.
class CofreSeguro {
  CofreSeguro([FlutterSecureStorage? armazenamento])
    : _armazenamento =
          armazenamento ??
          const FlutterSecureStorage(
            iOptions: IOSOptions(
              accessibility: KeychainAccessibility.first_unlock_this_device,
            ),
          );

  static const _chaveToken = 'sessao_token';
  static const _chaveUsuario = 'sessao_usuario';

  final FlutterSecureStorage _armazenamento;

  /// Sessão gravada, ou `null` se não houver (ou se o conteúdo estiver
  /// corrompido: nesse caso o cofre é limpo e o usuário entra de novo).
  Future<SessaoSalva?> ler() async {
    try {
      final token = await _armazenamento.read(key: _chaveToken);
      final usuario = await _armazenamento.read(key: _chaveUsuario);
      if (token == null || usuario == null) return null;
      return SessaoSalva(
        token: token,
        usuario: Usuario.fromJson(jsonDecode(usuario) as Map<String, Object?>),
      );
    } catch (erro) {
      // Nunca registra o conteúdo: só o tipo do problema.
      debugPrint('Sessão salva não pôde ser lida (${erro.runtimeType}).');
      await apagar();
      return null;
    }
  }

  Future<void> salvar(String token, Usuario usuario) async {
    await _armazenamento.write(key: _chaveToken, value: token);
    await _armazenamento.write(
      key: _chaveUsuario,
      value: jsonEncode(usuario.toJson()),
    );
  }

  /// Apaga a sessão (logout). Uma falha aqui não impede a saída.
  Future<void> apagar() async {
    try {
      await _armazenamento.delete(key: _chaveToken);
      await _armazenamento.delete(key: _chaveUsuario);
    } catch (erro) {
      debugPrint('Sessão não pôde ser apagada (${erro.runtimeType}).');
    }
  }
}
