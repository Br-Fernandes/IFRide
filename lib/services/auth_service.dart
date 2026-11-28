import 'dart:convert';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:if_ride/utils/api_error.dart';
import 'package:if_ride/utils/constants.dart';
import 'package:if_ride/utils/http_guard.dart';

class AuthService {
  final _storage = const FlutterSecureStorage();

  static const _jsonHeaders = {'Content-Type': 'application/json; charset=UTF-8'};

  Future<Map<String, String>> _authHeaders() async {
    final token = await _storage.read(key: tokenKey);
    return {
      ..._jsonHeaders,
      ...gatewayHeaders,
      if (token != null) 'Authorization': 'Bearer $token',
    };
  }

  Future<void> deleteAccount() async {
    final url = Uri.parse('$baseUrl/v1/users/me');
    final response = await http.delete(url, headers: await _authHeaders());

    if (!guardResponse(response)) throw Exception('Sessão expirada.');
    if (response.statusCode == 204 || response.statusCode == 200) return;
    throw Exception(apiErrorMessage(response, 'Erro ao excluir conta: ${response.statusCode}'));
  }
  Future<Map<String, dynamic>> registerPassenger({
    required String name,
    required String email,
    required String password,
    required String documentNumber,
    required String birthDate,
  }) async {
    final url = Uri.parse('$baseUrl/v1/auth/register');
    final response = await http.post(
      url,
      headers: {..._jsonHeaders, ...gatewayHeaders},
      body: jsonEncode({
        'name': name,
        'email': email,
        'password': password,
        'documentNumber': documentNumber,
        'birthDate': birthDate,
      }),
    );

    if (response.statusCode == 200 || response.statusCode == 201) {
      return jsonDecode(response.body);
    }
    // A API diferencia e-mail e CPF duplicados na mensagem do 409
    if (response.statusCode == 409) {
      throw Exception(apiErrorMessage(response, 'E-mail ou CPF já cadastrado.'));
    }
    if (response.statusCode == 400) {
      throw Exception(apiErrorMessage(
          response, 'Dados inválidos. Verifique os campos e tente novamente.'));
    }
    throw Exception(apiErrorMessage(response, 'Falha ao registrar: ${response.statusCode}'));
  }

  Future<void> updateProfile({required String name, String? city}) async {
    final url = Uri.parse('$baseUrl/v1/users/me');
    final body = <String, dynamic>{'name': name};
    if (city != null && city.isNotEmpty) body['city'] = city;

    final response = await http.patch(
      url,
      headers: await _authHeaders(),
      body: jsonEncode(body),
    );

    if (!guardResponse(response)) throw Exception('Sessão expirada.');
    if (response.statusCode == 200 || response.statusCode == 204) return;
    if (response.statusCode == 400) {
      throw Exception(apiErrorMessage(response, 'Dados inválidos.'));
    }
    throw Exception(apiErrorMessage(response, 'Erro ao atualizar perfil: ${response.statusCode}'));
  }

  /// Pede à API o envio do link de troca de senha. A troca em si acontece
  /// na página web aberta pelo link do e-mail (válido por 15 minutos).
  Future<void> forgotPassword(String email) async {
    final url = Uri.parse('$baseUrl/v1/auth/forgot-password');
    final response = await http.post(
      url,
      headers: {..._jsonHeaders, ...gatewayHeaders},
      body: jsonEncode({'email': email}),
    );

    // A API responde 200 mesmo para e-mail não cadastrado
    if (response.statusCode == 200) return;
    if (response.statusCode == 400) {
      throw Exception(apiErrorMessage(response, 'E-mail inválido.'));
    }
    throw Exception(apiErrorMessage(
        response, 'Não foi possível enviar o link (${response.statusCode}).'));
  }

  Future<Map<String, dynamic>> login({
    required String email,
    required String password,
  }) async {
    final url = Uri.parse('$baseUrl/v1/auth/login');
    final response = await http.post(
      url,
      headers: {..._jsonHeaders, ...gatewayHeaders},
      body: jsonEncode({'email': email, 'password': password}),
    );

    if (response.statusCode == 200) {
      return jsonDecode(response.body);
    }
    if (response.statusCode == 400 || response.statusCode == 401) {
      throw Exception('E-mail ou senha inválidos.');
    }
    throw Exception(apiErrorMessage(response, 'Não foi possível entrar (${response.statusCode}).'));
  }
}
