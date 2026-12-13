import 'dart:async';
import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:if_ride/models/chat_message.dart';
import 'package:if_ride/models/conversation.dart';
import 'package:if_ride/utils/api_error.dart';
import 'package:if_ride/utils/constants.dart';
import 'package:if_ride/utils/http_guard.dart';
import 'package:stomp_dart_client/stomp.dart';
import 'package:stomp_dart_client/stomp_config.dart';
class ChatService {
  static const _baseUrl = baseUrl;
  static final _wsUrl = '${baseUrl.replaceFirst('http', 'ws')}/ws';

  static const _ghostId = 'ghost-user-001';
  static const _ghostName = 'Usuário Fantasma';
  static const _mockCurrentUserId = 'mock-id-123';

  static const _ghostReplies = [
    'Olá! Sou o usuário fantasma 👻',
    'Recebi sua mensagem!',
    'Tudo funcionando por aqui.',
    'Backend e frontend conectados com sucesso!',
    'Pode testar à vontade.',
    'WebSocket operacional!',
  ];
  int _replyIndex = 0;

  final bool mockMode;
  void Function(ChatMessage)? _mockOnMessage;

  ChatService({this.mockMode = false});

  final _storage = const FlutterSecureStorage();
  StompClient? _stompClient;
  int _connectionGeneration = 0;

  Future<String?> _getToken() => _storage.read(key: 'jwt_token');

  /// Conecta ao WebSocket e inscreve na fila privada do usuário logado.
  ///
  /// A API entrega nessa fila todas as mensagens privadas do usuário (de
  /// qualquer carona e com qualquer pessoa), inclusive o eco das que ele
  /// enviou. A conexão deve ser mantida pelo controlador global do chat.
  Future<void> connect({
    required void Function(ChatMessage message) onMessage,
    required void Function() onConnected,
    required void Function(String error) onError,
  }) async {
    final generation = ++_connectionGeneration;
    if (mockMode) {
      _mockOnMessage = onMessage;
      Future.delayed(const Duration(milliseconds: 500), () {
        if (generation == _connectionGeneration) onConnected();
      });
      return;
    }

    final token = await _getToken();
    if (generation != _connectionGeneration) return;
    if (token == null) {
      onError('Token não encontrado. Faça login novamente.');
      return;
    }

    _stompClient = StompClient(
      config: StompConfig(
        // Token enviado como query param — lido pelo JwtHandshakeInterceptor
        url: '$_wsUrl?token=$token',
        webSocketConnectHeaders: gatewayHeaders,
        heartbeatOutgoing: const Duration(seconds: 10),
        heartbeatIncoming: const Duration(seconds: 10),
        onConnect: (frame) {
          if (generation != _connectionGeneration) return;
          onConnected();
          _stompClient!.subscribe(
            // O backend envia com convertAndSendToUser(email, "/queue/messages")
            destination: '/user/queue/messages',
            callback: (frame) {
              if (frame.body != null) {
                try {
                  final json = jsonDecode(frame.body!) as Map<String, dynamic>;
                  onMessage(ChatMessage.fromJson(json));
                } catch (_) {}
              }
            },
          );
        },
        onStompError: (frame) {
          if (generation == _connectionGeneration) {
            onError(frame.body ?? 'Erro STOMP');
          }
        },
        onWebSocketError: (error) {
          if (generation == _connectionGeneration) onError(error.toString());
        },
        onDisconnect: (_) {},
        reconnectDelay: const Duration(seconds: 5),
      ),
    );
    _stompClient!.activate();
  }

  bool get isConnected => mockMode || (_stompClient?.connected ?? false);

  /// Envia mensagem via STOMP → /app/chat.send
  ///
  /// Retorna false se não havia conexão para enviar. Um true NÃO garante a
  /// entrega: a API não devolve erro pelo WebSocket (ex.: conversa encerrada),
  /// a confirmação é o eco da mensagem em /user/queue/messages.
  bool sendMessage({
    required String rideId,
    required String recipientId,
    required String content,
  }) {
    if (mockMode) {
      // Ecoa a mensagem do usuário atual e depois responde como fantasma
      Future.delayed(const Duration(milliseconds: 800), () {
        final reply = _ghostReplies[_replyIndex % _ghostReplies.length];
        _replyIndex++;
        _mockOnMessage?.call(_mockMessage(rideId, reply));
      });
      return true;
    }

    final client = _stompClient;
    if (client == null || !client.connected) return false;

    try {
      client.send(
        destination: '/app/chat.send',
        body: jsonEncode({
          'rideId': rideId,
          'recipientId': recipientId,
          'content': content,
        }),
      );
      return true;
    } catch (_) {
      return false;
    }
  }

  ChatMessage _mockMessage(String rideId, String content) {
    return ChatMessage(
      id: 'mock-${DateTime.now().millisecondsSinceEpoch}',
      rideId: rideId,
      senderId: _ghostId,
      senderName: _ghostName,
      recipientId: _mockCurrentUserId,
      content: content,
      messageStatus: 'SENT',
      timestamp: DateTime.now(),
    );
  }

  /// Busca conversas do usuário logado.
  /// Lança exceção em caso de falha, para não confundir erro com "sem conversas".
  Future<List<Conversation>> getConversations() async {
    final token = await _getToken();
    if (token == null) return [];

    final response = await http.get(
      Uri.parse('$_baseUrl/v1/chat/conversations'),
      headers: {...gatewayHeaders, 'Authorization': 'Bearer $token'},
    );

    if (!guardResponse(response)) throw Exception('Sessão expirada.');
    if (response.statusCode == 200) {
      final list = jsonDecode(response.body) as List<dynamic>;
      return list
          .map((e) => Conversation.fromJson(e as Map<String, dynamic>))
          .toList();
    }
    throw Exception(apiErrorMessage(response, 'Erro ao buscar conversas.'));
  }

  /// Busca histórico de mensagens da viagem via REST
  Future<List<ChatMessage>> getHistory(String rideId) async {
    if (mockMode) {
      return [
        ChatMessage(
          id: 'hist-1',
          rideId: rideId,
          senderId: _ghostId,
          senderName: _ghostName,
          recipientId: _mockCurrentUserId,
          content: 'Histórico: primeira mensagem de teste.',
          messageStatus: 'READ',
          timestamp: DateTime.now().subtract(const Duration(minutes: 10)),
        ),
        ChatMessage(
          id: 'hist-2',
          rideId: rideId,
          senderId: _mockCurrentUserId,
          senderName: 'Eu',
          recipientId: _ghostId,
          content: 'Histórico: minha resposta.',
          messageStatus: 'READ',
          timestamp: DateTime.now().subtract(const Duration(minutes: 9)),
        ),
      ];
    }

    final token = await _getToken();
    if (token == null) {
      throw Exception('Token não encontrado. Faça login novamente.');
    }

    final response = await http.get(
      Uri.parse('$_baseUrl/v1/chat/messages/$rideId'),
      headers: {...gatewayHeaders, 'Authorization': 'Bearer $token'},
    );

    if (!guardResponse(response)) throw Exception('Sessão expirada.');
    if (response.statusCode == 200) {
      final list = jsonDecode(response.body) as List<dynamic>;
      return list
          .map((e) => ChatMessage.fromJson(e as Map<String, dynamic>))
          .toList();
    }
    throw Exception(apiErrorMessage(response, 'Erro ao buscar histórico.'));
  }

  /// Marca mensagem como lida
  Future<void> markAsRead(String messageId) async {
    final token = await _getToken();
    if (token == null) return;
    final response = await http.put(
      Uri.parse('$_baseUrl/v1/chat/messages/$messageId/read'),
      headers: {...gatewayHeaders, 'Authorization': 'Bearer $token'},
    );
    if (!guardResponse(response)) throw Exception('Sessão expirada.');
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception(
        apiErrorMessage(response, 'Erro ao marcar mensagem como lida.'),
      );
    }
  }

  void disconnect() {
    _connectionGeneration++;
    _stompClient?.deactivate();
    _stompClient = null;
    _mockOnMessage = null;
  }
}
