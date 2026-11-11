// URL base da API. Pode ser trocada sem mexer no código:
//   flutter run --dart-define=API_URL=http://10.0.2.2:8080
// Com o padrão (localhost) é preciso rodar: adb reverse tcp:8080 tcp:8080
const String baseUrl = String.fromEnvironment(
  'API_URL',
  defaultValue: 'http://localhost:8080',
);

// Valor do header X-Origin exigido pelo GatewayOriginFilter da API.
// Em produção quem envia é o API Gateway; localmente vem do dart_defines.local.json.
const String gatewayOrigin = String.fromEnvironment('GATEWAY_ORIGIN');

Map<String, String> get gatewayHeaders =>
    gatewayOrigin.isEmpty ? const {} : {'X-Origin': gatewayOrigin};

const String tokenKey = 'jwt_token';
const String userIdKey = 'user_id';
const String userNameKey = 'user_name';
const String userEmailKey = 'user_email';
const String userRoleKey = 'user_role';
