// Verifica se as telas cabem em aparelhos pequenos, com fonte grande,
// com teclado aberto e na horizontal. Qualquer "RenderFlex overflowed"
// (as faixas amarelas e pretas) faz o teste falhar e aponta o arquivo/linha.
//
// A API é simulada com dados propositalmente longos (nomes, modelos, motivos),
// então nada é enviado para o servidor.

import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:if_ride/controllers/auth_controller.dart';
import 'package:if_ride/controllers/global_chat_controller.dart';
import 'package:if_ride/controllers/new_ride_controller.dart';
import 'package:if_ride/models/ride.dart';
import 'package:if_ride/utils/constants.dart';
import 'package:if_ride/utils/themes.dart';
import 'package:if_ride/views/screens/account_screen.dart';
import 'package:if_ride/views/screens/auth_screen.dart';
import 'package:if_ride/views/screens/chat_screen.dart';
import 'package:if_ride/views/screens/conversations_screen.dart';
import 'package:if_ride/views/screens/edit_profile_screen.dart';
import 'package:if_ride/views/screens/home_screen.dart';
import 'package:if_ride/views/screens/new_ride_screen.dart';
import 'package:if_ride/views/screens/register_driver_screen.dart';
import 'package:if_ride/views/screens/ride_detail_screen.dart';
import 'package:if_ride/views/screens/vehicle_screen.dart';
import 'package:if_ride/views/screens/your_rides_screen.dart';

// ---------------------------------------------------------------------------
// Aparelhos simulados
// ---------------------------------------------------------------------------

class _Device {
  const _Device(this.name, this.size, {this.textScale = 1.0, this.keyboard = 0});
  final String name;
  final Size size;
  final double textScale;
  final double keyboard;
}

const _devices = [
  _Device('pequeno 320x568', Size(320, 568)),
  _Device('fonte 130% 360x640', Size(360, 640), textScale: 1.3),
  _Device('teclado aberto 360x640', Size(360, 640), keyboard: 300),
  _Device('horizontal 640x360', Size(640, 360)),
];

// ---------------------------------------------------------------------------
// Dados falsos (longos de propósito)
// ---------------------------------------------------------------------------

const _userId = 'u-1';
const _longName = 'Maria Aparecida dos Santos Albuquerque Ferreira';

Map<String, dynamic> _ride(String id, {String status = 'SCHEDULED'}) => {
      'id': id,
      'driver': {'id': _userId, 'name': _longName, 'cnhCategory': 'B'},
      'vehicle': {
        'id': 'v-1',
        'model': 'Volkswagen Gol Trendline 1.0 Flex Total',
        'plate': 'ABC1D23',
        'color': 'Prata Sirius Metálico',
        'owner': {'id': _userId, 'name': _longName},
      },
      'origin': 'Pires do Rio',
      'destination': 'IF Goiano',
      'pickupPoints': ['Praça da Matriz, em frente à igreja', 'Posto Ipiranga da saída'],
      'availableSeats': 4,
      'price': 1234.56,
      'departureTime': '2026-12-10T07:30:00Z',
      'rideStatus': status,
      'isRecurrent': true,
    };

Map<String, dynamic> _participant(String id, String status) => {
      'id': id,
      'ride': _ride('r-$id'),
      'passenger': {'id': 'p-$id', 'name': _longName},
      'status': status,
      'requestedAt': '2026-12-01T10:00:00Z',
    };

Map<String, dynamic> _page(List<Map<String, dynamic>> items) => {'content': items};

List<Map<String, dynamic>> _conversations() => [
      for (var i = 0; i < 6; i++)
        {
          'id': 'c-$i',
          'rideId': 'r-$i',
          'driverId': _userId,
          'driverName': _longName,
          'passengerId': 'p-$i',
          'passengerName': '$_longName $i',
          'lastMessage': 'Mensagem bem comprida para ver se a prévia da conversa quebra a linha corretamente',
          'lastMessageAt': '2026-12-01T10:0$i:00Z',
          'createdAt': '2026-12-01T09:00:00Z',
        },
    ];

List<Map<String, dynamic>> _messages() => [
      for (var i = 0; i < 12; i++)
        {
          'id': 'm-$i',
          'rideId': 'r-1',
          'senderId': i.isEven ? _userId : 'p-1',
          'senderName': _longName,
          'recipientId': i.isEven ? 'p-1' : _userId,
          'content': i % 3 == 0
              ? 'Oi! Vou estar na praça às 7h20, pode ser? Levo uma mochila grande e uma caixa.'
              : 'Combinado',
          'messageStatus': 'READ',
          'createdAt': '2026-12-01T10:${(10 + i).toString()}:00Z',
        },
    ];

Map<String, dynamic> _application(String status) => {
      'id': 'a-1',
      'requester': {'id': _userId, 'name': _longName},
      'applicationStatus': status,
      'cnhNumber': '12345678901',
      'cnhCategory': 'AB',
      'cnhExpiration': '2030-01-01',
      'rejectionReason': status == 'REJECTED'
          ? 'A foto da CNH enviada está ilegível e a data de validade não confere com o documento informado no cadastro.'
          : null,
    };

/// Simula a API. [role] decide se o "teste de motorista" do app passa.
MockClient _api({required String role}) {
  return MockClient((request) async {
    final path = request.url.path;
    http.Response json(Object body, [int code = 200]) => http.Response(
          jsonEncode(body),
          code,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );

    if (request.method != 'GET') return json({});
    if (RegExp(r'^/v1/driver/[^/]+/vehicles$').hasMatch(path)) {
      if (role == 'PASSENGER') return json({'message': 'Acesso negado'}, 403);
      return json([
        for (var i = 0; i < 3; i++) _ride('x')['vehicle'] as Map<String, dynamic>
      ]);
    }
    if (path == '/v1/rides' || path == '/v1/rides/me') {
      return json(_page([for (var i = 0; i < 5; i++) _ride('r-$i')]));
    }
    if (path == '/v1/ride-participant/me') {
      return json(_page([
        _participant('1', 'PENDING'),
        _participant('2', 'ACCEPTED'),
        _participant('3', 'REJECTED'),
      ]));
    }
    if (RegExp(r'^/v1/rides/[^/]+/participants$').hasMatch(path)) {
      return json(_page([
        _participant('1', 'PENDING'),
        _participant('2', 'ACCEPTED'),
        _participant('3', 'PENDING'),
      ]));
    }
    if (path == '/v1/driver-requests/me') {
      return json(_application(role == 'PASSENGER' ? 'REJECTED' : 'APPROVED'));
    }
    if (path == '/v1/chat/conversations') return json(_conversations());
    if (path.startsWith('/v1/chat/messages/')) return json(_messages());
    return json({});
  });
}

String _fakeJwt(String role) {
  String b64(Map<String, dynamic> m) =>
      base64Url.encode(utf8.encode(jsonEncode(m))).replaceAll('=', '');
  return '${b64({'alg': 'none'})}.'
      '${b64({'sub': 'teste@ifride.com', 'role': role, 'exp': 4102444800})}.sig';
}

// ---------------------------------------------------------------------------
// Infra do teste
// ---------------------------------------------------------------------------

class _Scenario {
  const _Scenario(this.name, this.build,
      {this.loggedIn = true, this.role = 'DRIVER', this.afterPump});
  final String name;
  final Widget Function() build;
  final bool loggedIn;
  final String role;
  final Future<void> Function(WidgetTester tester)? afterPump;
}

final _scenarios = <_Scenario>[
  _Scenario('Login', () => const AuthScreen(), loggedIn: false),
  _Scenario('Cadastro', () => const AuthScreen(), loggedIn: false,
      afterPump: (t) async {
    await t.ensureVisible(find.text('Clique aqui'));
    await t.tap(find.text('Clique aqui'));
    await t.pumpAndSettle();
  }),
  _Scenario('Cadastro com erros de validação', () => const AuthScreen(),
      loggedIn: false, afterPump: (t) async {
    await t.ensureVisible(find.text('Clique aqui'));
    await t.tap(find.text('Clique aqui'));
    await t.pumpAndSettle();
    await t.ensureVisible(find.text('Criar Conta'));
    await t.tap(find.text('Criar Conta'));
    await t.pumpAndSettle();
  }),
  _Scenario('Início (lista de caronas)', () => const HomeScreen()),
  _Scenario('Nova carona - passo 1', () => NewRideScreen()),
  _Scenario('Nova carona - passo 2', () => NewRideScreen(), afterPump: (t) async {
    Get.find<NewRideController>().stepIndex.value = 1;
    await t.pumpAndSettle();
  }),
  _Scenario('Nova carona - passo 3 (recorrente)', () => NewRideScreen(),
      afterPump: (t) async {
    final c = Get.find<NewRideController>();
    for (final d in c.weekDays) {
      d.enabled.value = true;
    }
    c.stepIndex.value = 2;
    await t.pumpAndSettle();
  }),
  _Scenario('Suas caronas', () => const YourRidesScreen()),
  _Scenario('Conversas', () => ConversationsScreen()),
  _Scenario('Chat', () => const ChatScreen(
        rideId: 'r-1',
        recipientId: 'p-1',
        recipientName: _longName,
        mockMode: true,
      )),
  _Scenario('Conta (motorista)', () => const AccountScreen()),
  _Scenario('Conta (passageiro com pedido recusado)', () => const AccountScreen(),
      role: 'PASSENGER'),
  _Scenario('Editar perfil', () => const EditProfileScreen()),
  _Scenario('Cadastro de motorista', () => RegisterDriverScreen(), role: 'PASSENGER'),
  _Scenario('Veículos', () => VehicleScreen()),
  _Scenario('Detalhe da carona (motorista)',
      () => RideDetailScreen(ride: RideResponse.fromJson(_ride('r-1')))),
  _Scenario('Detalhe da carona (passageiro)',
      () => RideDetailScreen(ride: RideResponse.fromJson(_ride('r-1'))),
      role: 'PASSENGER'),

  // Janelas que abrem por cima das telas
  _Scenario('Janela: esqueci a senha', () => const AuthScreen(), loggedIn: false,
      afterPump: (t) async {
    await t.ensureVisible(find.text('Esqueceu a senha?'));
    await t.tap(find.text('Esqueceu a senha?'));
    await t.pumpAndSettle();
  }),
  _Scenario('Janela: escolher cidade', () => NewRideScreen(), afterPump: (t) async {
    await t.tap(find.text('Selecione a cidade').first);
    await t.pumpAndSettle();
  }),
  _Scenario('Janela: escolher veículo', () => NewRideScreen(), afterPump: (t) async {
    await t.ensureVisible(find.text('Selecione o veículo'));
    await t.tap(find.text('Selecione o veículo'));
    await t.pumpAndSettle();
  }),
  _Scenario('Janela: valor da carona', () => NewRideScreen(), afterPump: (t) async {
    Get.find<NewRideController>().stepIndex.value = 1;
    await t.pumpAndSettle();
    await t.ensureVisible(find.byKey(const Key('ride_price_value')));
    await t.tap(find.byKey(const Key('ride_price_value')));
    await t.pumpAndSettle();
  }),
  _Scenario('Janela: adicionar veículo', () => VehicleScreen(), afterPump: (t) async {
    await t.tap(find.byIcon(Icons.add).first);
    await t.pumpAndSettle();
  }),
];

Future<void> _login(String role) async {
  FlutterSecureStorage.setMockInitialValues({
    tokenKey: _fakeJwt(role),
    userIdKey: _userId,
    userNameKey: _longName,
    userEmailKey: 'teste@ifride.com',
    userRoleKey: role,
  });
}

/// O ambiente de teste usa uma fonte em que cada letra é um quadrado, bem mais
/// larga que a real. Carrega a Roboto e os ícones que vêm com o Flutter para
/// as medidas baterem com as do celular.
Future<void> _loadRealFonts() async {
  final exe = Platform.resolvedExecutable.replaceAll('\\', '/');
  final cache = exe.substring(0, exe.indexOf('/bin/cache/') + '/bin/cache/'.length);
  final dir = Directory('${cache}artifacts/material_fonts');

  final roboto = FontLoader('Roboto');
  for (final f in dir.listSync().whereType<File>()) {
    final name = f.path.replaceAll('\\', '/').split('/').last;
    if (name.startsWith('roboto') && name.endsWith('.ttf') && !name.contains('italic')) {
      roboto.addFont(Future.value(ByteData.sublistView(f.readAsBytesSync())));
    }
  }
  await roboto.load();

  final icons = FontLoader('MaterialIcons')
    ..addFont(Future.value(ByteData.sublistView(
        File('${dir.path}/materialicons-regular.otf').readAsBytesSync())));
  await icons.load();
}

void main() {
  setUpAll(_loadRealFonts);
  // Toque que não acerta o alvo (ex.: botão fora da tela) faz o teste falhar
  WidgetController.hitTestWarningShouldBeFatal = true;

  for (final scenario in _scenarios) {
    group(scenario.name, () {
      for (final device in _devices) {
        testWidgets(device.name, (tester) async {
          Get.reset();
          Get.testMode = true;
          if (scenario.loggedIn) {
            await _login(scenario.role);
          } else {
            FlutterSecureStorage.setMockInitialValues({});
          }

          tester.view.devicePixelRatio = 1.0;
          tester.view.physicalSize = device.size;
          tester.view.viewInsets = FakeViewPadding(bottom: device.keyboard);
          tester.platformDispatcher.textScaleFactorTestValue = device.textScale;
          addTearDown(tester.view.reset);
          addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

          final overflows = <String>[];
          final previousHandler = FlutterError.onError;
          FlutterError.onError = (details) {
            final text = details.exceptionAsString();
            if (text.contains('overflowed')) {
              final where = RegExp(r'lib/[\w/]+\.dart:\d+')
                  .allMatches(details.toString())
                  .map((m) => m.group(0))
                  .toSet()
                  .join(', ');
              overflows.add('${text.split('\n').first}  [$where]');
            } else {
              previousHandler?.call(details);
            }
          };

          try {
            await http.runWithClient(() async {
              Get.put(AuthController(), permanent: true);
              if (scenario.name == 'Conversas' || scenario.name == 'Chat') {
                Get.put(GlobalChatController(mockMode: true));
              }
              await tester.pumpWidget(GetMaterialApp(
                theme: ThemeColors.lightTheme,
                debugShowCheckedModeBanner: false,
                home: scenario.build(),
              ));
              await tester.pumpAndSettle(const Duration(milliseconds: 100));
              if (scenario.afterPump != null) await scenario.afterPump!(tester);
              await tester.pumpAndSettle(const Duration(milliseconds: 100));
            }, () => _api(role: scenario.role));
            // Deixa snackbars/timers terminarem antes de encerrar o teste
            await tester.pump(const Duration(seconds: 10));
            await tester.pumpWidget(const SizedBox());
            await tester.pump(const Duration(seconds: 10));
          } finally {
            FlutterError.onError = previousHandler;
          }

          expect(overflows, isEmpty,
              reason: '${scenario.name} / ${device.name}:\n${overflows.join('\n')}');
        });
      }
    });
  }
}
