import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:plotter/core/api/plotter_api.dart';
import 'package:plotter/core/dados/plotter_crud.dart';
import 'package:plotter/core/modelos/usuario.dart';
import 'package:plotter/features/autenticacao/cofre_seguro.dart';
import 'package:plotter/features/autenticacao/sessao.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../../apoio/login_falso.dart';

class _CofreMock extends Mock implements CofreSeguro {}

/// Testes de unidade da sessão (Etapa 8): login, sessão salva, expiração e
/// saída. O servidor é simulado ([LoginFalso]) e o cofre fica em memória.
void main() {
  late LoginFalso servidor;
  late PlotterApi api;
  late PlotterCrud crud;
  late Sessao sessao;
  var notificacoes = 0;

  setUp(() async {
    FlutterSecureStorage.setMockInitialValues({});
    servidor = LoginFalso();
    api = servidor.criarApi();
    crud = await PlotterCrud.abrir(
      factory: databaseFactoryFfiNoIsolate,
      caminho: inMemoryDatabasePath,
    );
    sessao = Sessao(api: api, cofre: CofreSeguro(), crud: crud);
    notificacoes = 0;
    sessao.addListener(() => notificacoes++);
  });

  tearDown(() => crud.fechar());

  group('entrar', () {
    test('com credenciais certas guarda o token e passa a enviá-lo', () async {
      // Act
      await sessao.entrar('  $emailDeTeste ', senhaDeTeste);

      // Assert
      expect(sessao.autenticada, isTrue);
      expect(sessao.usuario?.email, emailDeTeste);
      expect(notificacoes, 1);
      expect((await CofreSeguro().ler())?.token, servidor.token);

      await api.listarTalhoes(); // rota protegida
      expect(
        servidor.pedidos.last.headers['Authorization'],
        'Bearer ${servidor.token}',
      );
      expect(
        servidor.pedidos.first.headers.containsKey('Authorization'),
        isFalse,
        reason: 'o login não leva token',
      );
    });

    test('com senha errada não guarda nada', () async {
      await expectLater(
        sessao.entrar(emailDeTeste, 'errada'),
        throwsA(
          isA<ApiException>()
              .having(
                (e) => e.mensagem,
                'mensagem',
                'E-mail ou senha incorretos.',
              )
              .having((e) => e.naoAutorizado, 'naoAutorizado', isTrue),
        ),
      );
      expect(sessao.autenticada, isFalse);
      expect(api.temToken, isFalse);
      expect(await CofreSeguro().ler(), isNull);
    });

    test('se o cofre falhar, a sessão vale só até fechar o app', () async {
      // Arrange: o Keystore recusa a gravação.
      registerFallbackValue(usuarioDeTeste);
      final cofre = _CofreMock();
      when(() => cofre.salvar(any(), any()))
          .thenThrow(Exception('Keystore indisponível'));
      final semCofre = Sessao(api: api, cofre: cofre);

      // Act
      await semCofre.entrar(emailDeTeste, senhaDeTeste);

      // Assert: tentou gravar, falhou, e o login vale assim mesmo.
      verify(() => cofre.salvar(servidor.token, any())).called(1);
      expect(semCofre.autenticada, isTrue);
    });

    test('sem servidor configurado não há login', () async {
      final local = Sessao(api: null, cofre: CofreSeguro());
      await expectLater(
        local.entrar(emailDeTeste, senhaDeTeste),
        throwsA(isA<ApiException>()),
      );
    });
  });

  group('restaurar', () {
    test('sessão salva no prazo é recuperada sem novo login', () async {
      await CofreSeguro().salvar(servidor.token, usuarioDeTeste);

      await sessao.restaurar();

      expect(sessao.autenticada, isTrue);
      expect(api.temToken, isTrue);
      expect(sessao.consumirAviso(), isNull);
    });

    test('token vencido é apagado e a tela de login recebe o motivo', () async {
      final vencido = tokenDeTeste(
        expiraEm: DateTime.now().subtract(const Duration(minutes: 1)),
      );
      await CofreSeguro().salvar(vencido, usuarioDeTeste);

      await sessao.restaurar();

      expect(sessao.autenticada, isFalse);
      expect(await CofreSeguro().ler(), isNull);
      expect(crud.talhoes, isEmpty, reason: 'os dados também saem do aparelho');
      expect(sessao.consumirAviso(), Sessao.avisoSessaoExpirada);
      expect(
        sessao.consumirAviso(),
        isNull,
        reason: 'o aviso é entregue uma vez',
      );
    });

    test('usa o relógio para decidir a validade', () async {
      final vence = DateTime.utc(2026, 12, 10);
      await CofreSeguro().salvar(tokenDeTeste(expiraEm: vence), usuarioDeTeste);
      final depois = Sessao(
        api: api,
        cofre: CofreSeguro(),
        relogio: () => vence.add(const Duration(seconds: 1)),
      );

      await depois.restaurar();

      expect(depois.autenticada, isFalse);
    });

    test('sem sessão salva continua desconectada', () async {
      await sessao.restaurar();
      expect(sessao.autenticada, isFalse);
      expect(notificacoes, 0);
    });
  });

  group('sair', () {
    test('apaga token, cofre e cópia local dos dados', () async {
      await sessao.entrar(emailDeTeste, senhaDeTeste);
      expect(crud.talhoes, isNotEmpty);

      await sessao.sair();

      expect(sessao.autenticada, isFalse);
      expect(sessao.usuario, isNull);
      expect(api.temToken, isFalse);
      expect(await CofreSeguro().ler(), isNull);
      expect(crud.talhoes, isEmpty);
      expect(crud.registros, isEmpty);
    });

    test('token recusado pelo servidor encerra a sessão com aviso', () async {
      await sessao.entrar(emailDeTeste, senhaDeTeste);
      servidor.recusarToken = true;

      await expectLater(api.listarTalhoes(), throwsA(isA<ApiException>()));
      await pumpEventQueue();

      expect(sessao.autenticada, isFalse);
      expect(sessao.consumirAviso(), Sessao.avisoSessaoExpirada);
    });

    test(
      'mesmo se a limpeza falhar, a sessão termina e o app é avisado',
      () async {
        registerFallbackValue(usuarioDeTeste);
        final cofre = _CofreMock();
        when(() => cofre.salvar(any(), any())).thenAnswer((_) async {});
        when(cofre.apagar).thenThrow(Exception('Keystore indisponível'));
        final comFalha = Sessao(api: api, cofre: cofre);
        await comFalha.entrar(emailDeTeste, senhaDeTeste);
        var avisado = false;
        comFalha.addListener(() => avisado = true);

        await comFalha.sair();

        expect(comFalha.autenticada, isFalse);
        expect(api.temToken, isFalse);
        expect(avisado, isTrue);
      },
    );

    test('sair sem estar conectado não faz nada', () async {
      await sessao.sair();
      expect(notificacoes, 0);
    });
  });

  test('Usuario converte de e para JSON', () {
    final json = usuarioDeTeste.toJson();
    final copia = Usuario.fromJson(json);
    expect(
      (copia.id, copia.nome, copia.email),
      (usuarioDeTeste.id, usuarioDeTeste.nome, usuarioDeTeste.email),
    );
  });
}
