import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:plotter/features/lembretes/lembretes.dart';
import 'package:plotter/features/lembretes/notificacoes_locais.dart';
import 'package:timezone/timezone.dart' as tz;

// Mocks (Aula 22): substituem o plugin nativo, que só funciona num aparelho
// de verdade. Cada teste diz o que o "sistema" responde e confere o que a
// classe pediu a ele.
class _PluginMock extends Mock implements FlutterLocalNotificationsPlugin {}

class _AndroidMock extends Mock
    implements AndroidFlutterLocalNotificationsPlugin {}

class _IosMock extends Mock implements IOSFlutterLocalNotificationsPlugin {}

class _PermissoesIosMock extends Mock implements NotificationsEnabledOptions {}

/// Testes de unidade de `NotificacoesLocais`, a ponte entre o app e o
/// plugin `flutter_local_notifications` (recurso nativo da Etapa 7).
void main() {
  late _PluginMock plugin;
  late _AndroidMock android;
  late NotificacoesLocais notificacoes;

  setUpAll(() {
    registerFallbackValue(const InitializationSettings());
    registerFallbackValue(const NotificationDetails());
    registerFallbackValue(tz.TZDateTime.utc(2026));
    registerFallbackValue(AndroidScheduleMode.exact);
  });

  setUp(() {
    plugin = _PluginMock();
    android = _AndroidMock();
    when(
      () => plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >(),
    ).thenReturn(android);
    when(
      () => plugin
          .resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin
          >(),
    ).thenReturn(null);
    notificacoes = NotificacoesLocais(plugin);
  });

  tearDown(() => debugDefaultTargetPlatformOverride = null);

  group('inicializar', () {
    test('no Android prepara o plugin e repassa o toque no lembrete', () async {
      // Arrange
      when(
        () => plugin.initialize(
          settings: any(named: 'settings'),
          onDidReceiveNotificationResponse: any(
            named: 'onDidReceiveNotificationResponse',
          ),
        ),
      ).thenAnswer((_) async => true);
      final tocados = <int>[];

      // Act
      final disponivel = await notificacoes.inicializar(aoTocar: tocados.add);
      final aoReceber =
          verify(
                () => plugin.initialize(
                  settings: any(named: 'settings'),
                  onDidReceiveNotificationResponse: captureAny(
                    named: 'onDidReceiveNotificationResponse',
                  ),
                ),
              ).captured.single
              as DidReceiveNotificationResponseCallback;
      aoReceber(
        const NotificationResponse(
          notificationResponseType:
              NotificationResponseType.selectedNotification,
          payload: '5',
        ),
      );
      aoReceber(
        const NotificationResponse(
          notificationResponseType:
              NotificationResponseType.selectedNotification,
          payload: 'inválido',
        ),
      );

      // Assert
      expect(disponivel, isTrue);
      expect(tocados, [5]);
    });

    test('fora do celular o recurso fica indisponível', () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.windows;

      expect(await notificacoes.inicializar(aoTocar: (_) {}), isFalse);
      verifyNever(() => plugin.initialize(settings: any(named: 'settings')));
    });
  });

  group('lembrete que abriu o app', () {
    test('devolve o talhão do lembrete tocado com o app fechado', () async {
      when(() => plugin.getNotificationAppLaunchDetails()).thenAnswer(
        (_) async => const NotificationAppLaunchDetails(
          true,
          notificationResponse: NotificationResponse(
            notificationResponseType:
                NotificationResponseType.selectedNotification,
            payload: '3',
          ),
        ),
      );
      expect(await notificacoes.talhaoQueAbriuOApp(), 3);
    });

    test('app aberto normalmente não tem talhão', () async {
      when(() => plugin.getNotificationAppLaunchDetails())
          .thenAnswer((_) async => const NotificationAppLaunchDetails(false));
      expect(await notificacoes.talhaoQueAbriuOApp(), isNull);
    });
  });

  group('permissão', () {
    test('no Android consulta e pede POST_NOTIFICATIONS', () async {
      when(() => android.areNotificationsEnabled())
          .thenAnswer((_) async => false);
      when(() => android.requestNotificationsPermission())
          .thenAnswer((_) async => true);

      expect(await notificacoes.permissaoConcedida(), isFalse);
      expect(await notificacoes.pedirPermissao(), isTrue);
    });

    test('no iOS usa as permissões do Keychain de notificações', () async {
      final ios = _IosMock();
      final permissoes = _PermissoesIosMock();
      when(() => permissoes.isEnabled).thenReturn(true);
      when(
        () => plugin
            .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin
            >(),
      ).thenReturn(null);
      when(
        () => plugin
            .resolvePlatformSpecificImplementation<
              IOSFlutterLocalNotificationsPlugin
            >(),
      ).thenReturn(ios);
      when(ios.checkPermissions).thenAnswer((_) async => permissoes);
      when(() => ios.requestPermissions(alert: true, badge: true, sound: true))
          .thenAnswer((_) async => false);

      expect(await notificacoes.permissaoConcedida(), isTrue);
      expect(await notificacoes.pedirPermissao(), isFalse);
    });

    test('sem implementação da plataforma, não há permissão', () async {
      when(
        () => plugin
            .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin
            >(),
      ).thenReturn(null);

      expect(await notificacoes.permissaoConcedida(), isFalse);
      expect(await notificacoes.pedirPermissao(), isFalse);
    });
  });

  test('agendar envia o lembrete ao sistema, sem alarme exato', () async {
    // Arrange
    when(
      () => plugin.zonedSchedule(
        id: any(named: 'id'),
        scheduledDate: any(named: 'scheduledDate'),
        notificationDetails: any(named: 'notificationDetails'),
        androidScheduleMode: any(named: 'androidScheduleMode'),
        title: any(named: 'title'),
        body: any(named: 'body'),
        payload: any(named: 'payload'),
      ),
    ).thenAnswer((_) async {});
    final quando = DateTime(2026, 12, 5, 7);

    // Act
    await notificacoes.agendar(
      Lembrete(
        id: 9,
        talhaoId: 2,
        quando: quando,
        titulo: 'Aplicação agendada para hoje',
        corpo: 'Fungicida em Talhão 02',
      ),
    );

    // Assert
    final capturado =
        verify(
              () => plugin.zonedSchedule(
                id: 9,
                scheduledDate: captureAny(named: 'scheduledDate'),
                notificationDetails: any(named: 'notificationDetails'),
                androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
                title: 'Aplicação agendada para hoje',
                body: 'Fungicida em Talhão 02',
                payload: '2',
              ),
            ).captured.single
            as tz.TZDateTime;
    expect(capturado.isAtSameMomentAs(quando), isTrue);
  });

  test('cancelar e abrir as configurações vão direto ao plugin', () async {
    when(() => plugin.cancelAll()).thenAnswer((_) async {});
    when(() => plugin.openAppNotificationSettings())
        .thenAnswer((_) async => true);

    await notificacoes.cancelarTodos();
    await notificacoes.abrirConfiguracoes();

    verify(() => plugin.cancelAll()).called(1);
    verify(() => plugin.openAppNotificationSettings()).called(1);
  });
}
