import 'dart:convert';
import 'package:http/http.dart' as http;

// Mensagem que a API devolve (403) quando o usuário ainda não confirmou o e-mail.
const _emailNotVerifiedHint = 'Verifique seu e-mail';

// Corpo devolvido pelo GatewayOriginFilter quando falta o header X-Origin.
const _gatewayBlocked = 'Direct access not allowed';

Map<String, dynamic>? _decodeBody(http.Response response) {
  try {
    final body = jsonDecode(utf8.decode(response.bodyBytes));
    return body is Map<String, dynamic> ? body : null;
  } catch (_) {
    return null;
  }
}

// Extrai a mensagem de erro enviada pela API (campo 'message' do ErrorResponse).
// Usa [fallback] quando a resposta não traz uma mensagem legível.
String apiErrorMessage(http.Response response, String fallback) {
  final body = _decodeBody(response);
  if (body == null) return fallback;

  if (body['error'] == _gatewayBlocked) {
    return 'A API bloqueou o acesso direto (header X-Origin ausente). '
        'Rode o app com --dart-define-from-file=dart_defines.local.json.';
  }

  final message = body['message']?.toString().trim();
  if (message == null || message.isEmpty) return fallback;
  return message;
}

bool isEmailNotVerified(http.Response response) {
  if (response.statusCode != 403) return false;
  final message = _decodeBody(response)?['message']?.toString() ?? '';
  return message.contains(_emailNotVerifiedHint);
}

// 403 por falta de permissão (role). Exclui os 403 de e-mail não verificado
// e de bloqueio do gateway, que não dizem nada sobre o papel do usuário.
bool isPermissionDenied(http.Response response) {
  if (response.statusCode != 403) return false;
  if (isEmailNotVerified(response)) return false;
  return _decodeBody(response)?['error'] != _gatewayBlocked;
}
