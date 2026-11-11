import 'dart:convert';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:if_ride/models/driver_application.dart';
import 'package:if_ride/utils/api_error.dart';
import 'package:if_ride/utils/constants.dart';
import 'package:if_ride/utils/http_guard.dart';

class DriverService {
  final _storage = const FlutterSecureStorage();

  Future<Map<String, String>> _authHeaders() async {
    final token = await _storage.read(key: tokenKey);
    return {
      'Content-Type': 'application/json; charset=UTF-8',
      ...gatewayHeaders,
      if (token != null) 'Authorization': 'Bearer $token',
    };
  }

  Future<DriverApplicationSummary> getMyApplication() async {
    final url = Uri.parse('$baseUrl/v1/driver-requests/me');
    final response = await http.get(url, headers: await _authHeaders());

    if (!guardResponse(response)) throw Exception('Sessão expirada.');
    if (response.statusCode == 200) {
      return DriverApplicationSummary.fromJson(jsonDecode(response.body));
    }
    if (response.statusCode == 404) {
      throw Exception('Nenhuma solicitação encontrada.');
    }
    throw Exception(apiErrorMessage(response, 'Erro ao buscar solicitação: ${response.statusCode}'));
  }

  // Envia solicitação de upgrade para motorista (CNH + dados da habilitação)
  // O backend valida que requesterId == usuário logado
  Future<DriverApplicationSummary> applyForDriver(DriverApplicationRequest request) async {
    final url = Uri.parse('$baseUrl/v1/driver-requests');
    final response = await http.post(
      url,
      headers: await _authHeaders(),
      body: jsonEncode(request.toJson()),
    );

    if (!guardResponse(response)) throw Exception('Sessão expirada.');
    if (response.statusCode == 201 || response.statusCode == 200) {
      return DriverApplicationSummary.fromJson(jsonDecode(response.body));
    }
    // 409 cobre: CNH já usada, já é motorista, solicitação pendente ou cadastro inconsistente
    if (response.statusCode == 409) {
      throw Exception(apiErrorMessage(
          response, 'Você já possui uma solicitação ativa ou já é motorista.'));
    }
    if (response.statusCode == 403) {
      throw Exception(apiErrorMessage(
          response, 'Você não tem permissão para fazer esta solicitação.'));
    }
    if (response.statusCode == 400) {
      throw Exception(apiErrorMessage(response, 'Dados da CNH inválidos. Verifique os campos.'));
    }
    throw Exception(apiErrorMessage(response, 'Erro ao enviar solicitação: ${response.statusCode}'));
  }
}
