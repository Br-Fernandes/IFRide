import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:if_ride/utils/api_error.dart';

http.Response _response(int status, Object body) => http.Response.bytes(
      utf8.encode(body is String ? body : jsonEncode(body)),
      status,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );

void main() {
  group('apiErrorMessage', () {
    test('usa o campo message do ErrorResponse', () {
      final r = _response(409, {
        'message': 'Não é possível cadastrar o usuário. O CPF já está cadastrado!',
        'details': null,
        'statusCode': 409,
      });
      expect(apiErrorMessage(r, 'fallback'),
          'Não é possível cadastrar o usuário. O CPF já está cadastrado!');
    });

    test('usa o fallback quando não há message', () {
      final r = _response(400, {'title': 'Bad Request', 'detail': 'Invalid request content.'});
      expect(apiErrorMessage(r, 'Dados inválidos.'), 'Dados inválidos.');
    });

    test('usa o fallback quando o corpo não é JSON', () {
      expect(apiErrorMessage(_response(500, 'erro'), 'Falhou'), 'Falhou');
    });

    test('explica o bloqueio do gateway', () {
      final r = _response(403, {'error': 'Direct access not allowed'});
      expect(apiErrorMessage(r, 'fallback'), contains('X-Origin'));
    });
  });

  group('classificação de 403', () {
    final emailNotVerified = _response(403, {
      'message': 'Verifique seu e-mail antes de acessar este recurso.',
      'statusCode': 403,
    });
    final accessDenied = _response(403, {
      'message': 'Acesso negado. Você não tem permissão para realizar esta operação.',
      'statusCode': 403,
    });
    final gateway = _response(403, {'error': 'Direct access not allowed'});

    test('e-mail não verificado', () {
      expect(isEmailNotVerified(emailNotVerified), isTrue);
      expect(isPermissionDenied(emailNotVerified), isFalse);
    });

    test('falta de permissão (role)', () {
      expect(isPermissionDenied(accessDenied), isTrue);
      expect(isEmailNotVerified(accessDenied), isFalse);
    });

    test('bloqueio do gateway não é falta de permissão', () {
      expect(isPermissionDenied(gateway), isFalse);
    });

    test('status diferente de 403 não é classificado', () {
      expect(isPermissionDenied(_response(200, {})), isFalse);
      expect(isEmailNotVerified(_response(401, {})), isFalse);
    });
  });
}
