import 'dart:async';

import 'package:get/get.dart';
import 'package:if_ride/controllers/auth_controller.dart';
import 'package:if_ride/controllers/global_chat_controller.dart';
import 'package:if_ride/models/chat_message.dart';
import 'package:if_ride/models/conversation.dart';
import 'package:if_ride/models/user.dart';
import 'package:if_ride/services/chat_service.dart';

/// Situação da conversa para envio de mensagens.
enum ChatAvailability {
  /// Consultando a API (ou aguardando a conversa ser criada após o aceite).
  checking,
  ready,
  /// A carona foi finalizada e a API encerrou a conversa.
  blocked,
  /// A conversa não existe (ex.: passageiro ainda não aceito).
  unavailable,
}

enum SendResult { sent, notConnected, failed, blocked }

class ChatController extends GetxController {
  final String rideId;
  final String recipientId;
  final String recipientName;

  final bool mockMode;

  ChatController({
    required this.rideId,
    required this.recipientId,
    required this.recipientName,
    this.mockMode = false,
  });

  // A conversa é criada de forma assíncrona pela API depois que o motorista
  // aceita o passageiro, então pode ainda não existir ao abrir o chat.
  static const _conversationRetries = 5;
  static const _conversationRetryDelay = Duration(milliseconds: 1500);

  // A API não devolve erro pelo WebSocket; sem o eco da mensagem nesse
  // intervalo, o envio é considerado falho.
  static const _echoTimeout = Duration(seconds: 6);

  late final GlobalChatController _globalChatController =
      Get.find<GlobalChatController>();
  late final ChatService _chatService = _globalChatController.chatService;
  StreamSubscription<ChatMessage>? _messageSubscription;

  final messages = <ChatMessage>[].obs;
  final isLoadingMessages = false.obs;
  final availability = ChatAvailability.checking.obs;

  final _pendingEchoes = <_PendingEcho>[];

  RxBool get isConnected => _globalChatController.isConnected;
  RxnString get connectionError => _globalChatController.connectionError;

  // Mantido para compatibilidade com ChatScreen
  RxString get otherUserName => recipientName.obs;

  bool get canSend => availability.value == ChatAvailability.ready;

  @override
  void onInit() {
    super.onInit();
    _loadHistory();
    _connectWebSocket();
    _loadAvailability();
  }

  // O controller é criado com Get.put dentro do build da ChatScreen. Zerar o
  // badge no onInit alterava o unreadCounts (observado pelos badges da barra
  // e da lista de conversas) durante o build: "setState() called during
  // build". O onReady roda depois do primeiro frame.
  @override
  void onReady() {
    super.onReady();
    _globalChatController.openConversation(
      rideId: rideId,
      otherUserId: recipientId,
    );
  }

  @override
  void onClose() {
    for (final pending in _pendingEchoes) {
      if (!pending.completer.isCompleted) pending.completer.complete(false);
    }
    _pendingEchoes.clear();
    _messageSubscription?.cancel();
    _globalChatController.closeConversation(
      rideId: rideId,
      otherUserId: recipientId,
    );
    super.onClose();
  }

  Future<void> _loadHistory() async {
    isLoadingMessages.value = true;
    try {
      final history = await _chatService.getHistory(rideId);
      // O motorista recebe o histórico com todos os passageiros da carona
      final conversationMessages =
          history.where(_isFromThisConversation).toList();
      messages.assignAll(conversationMessages);
      final userId = Get.find<AuthController>().currentUser.value?.id;
      for (final message in conversationMessages) {
        if (message.recipientId == userId && message.messageStatus != 'READ') {
          await _globalChatController.markMessageAsRead(message.id);
        }
      }
    } catch (_) {
      // histórico vazio não é erro crítico
    } finally {
      isLoadingMessages.value = false;
    }
  }

  void _connectWebSocket() {
    _messageSubscription = _globalChatController.messages.listen((msg) {
      if (!_isFromThisConversation(msg)) return;
      _confirmEcho(msg);
      if (!messages.any((m) => m.id == msg.id)) {
        messages.add(msg);
      }
    });
  }

  bool _isFromThisConversation(ChatMessage msg) =>
      msg.belongsToConversation(rideId: rideId, otherUserId: recipientId);

  /// Consulta a conversa na API, repetindo enquanto ela ainda não foi criada.
  Future<void> _loadAvailability({int attempts = _conversationRetries}) async {
    if (mockMode) {
      availability.value = ChatAvailability.ready;
      return;
    }
    availability.value = ChatAvailability.checking;

    for (var attempt = 1; attempt <= attempts; attempt++) {
      final Conversation? conversation;
      try {
        conversation = await _findConversation();
      } catch (_) {
        // Falha ao consultar não deve travar o chat; o envio ainda é verificado pelo eco
        availability.value = ChatAvailability.ready;
        return;
      }
      if (isClosed) return;

      if (conversation != null) {
        availability.value =
            conversation.isBlocked ? ChatAvailability.blocked : ChatAvailability.ready;
        return;
      }
      if (attempt < attempts) await Future.delayed(_conversationRetryDelay);
      if (isClosed) return;
    }
    availability.value = ChatAvailability.unavailable;
  }

  Future<Conversation?> _findConversation() async {
    final conversations = await _chatService.getConversations();
    return conversations.firstWhereOrNull(
      (c) => c.isWith(rideId: rideId, otherUserId: recipientId),
    );
  }

  /// Chamado pela tela quando a conversa não estava disponível.
  Future<void> retryAvailability() => _loadAvailability();

  void _confirmEcho(ChatMessage msg) {
    // O eco da mensagem enviada vem com o usuário logado como remetente
    if (msg.senderId == recipientId) return;
    final index = _pendingEchoes.indexWhere((p) => p.content == msg.content);
    if (index == -1) return;
    final pending = _pendingEchoes.removeAt(index);
    if (!pending.completer.isCompleted) pending.completer.complete(true);
  }

  /// Chamado por NewMessageController
  Future<SendResult> save(String text, User user) async {
    final content = text.trim();
    if (content.isEmpty) return SendResult.sent;
    if (availability.value == ChatAvailability.blocked) return SendResult.blocked;

    final pending = _PendingEcho(content);
    if (!mockMode) _pendingEchoes.add(pending);

    final handedOff = _chatService.sendMessage(
      rideId: rideId,
      recipientId: recipientId,
      content: content,
    );
    if (!handedOff) {
      _pendingEchoes.remove(pending);
      return SendResult.notConnected;
    }
    if (mockMode) return SendResult.sent;

    final delivered = await pending.completer.future.timeout(
      _echoTimeout,
      onTimeout: () => false,
    );
    _pendingEchoes.remove(pending);
    // Saiu da tela antes da confirmação: não há como saber, então não acusa erro
    if (delivered || isClosed) return SendResult.sent;

    // A carona pode ter sido finalizada com o chat aberto
    await _loadAvailability(attempts: 1);
    return availability.value == ChatAvailability.blocked
        ? SendResult.blocked
        : SendResult.failed;
  }
}

class _PendingEcho {
  _PendingEcho(this.content);
  final String content;
  final completer = Completer<bool>();
}
