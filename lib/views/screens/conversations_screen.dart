import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:if_ride/controllers/auth_controller.dart';
import 'package:if_ride/controllers/global_chat_controller.dart';
import 'package:if_ride/models/chat_message.dart';
import 'package:if_ride/models/conversation.dart';
import 'package:if_ride/services/chat_service.dart';
import 'package:if_ride/views/screens/chat_screen.dart';
import 'package:if_ride/views/widgets/unread_badge.dart';

class ConversationsScreen extends StatefulWidget {
  const ConversationsScreen({super.key});

  @override
  State<ConversationsScreen> createState() => _ConversationsScreenState();
}

class _ConversationsScreenState extends State<ConversationsScreen> {
  final _chatService = ChatService();
  List<Conversation> _conversations = [];
  final Map<(String, String), ChatMessage> _latestMessages = {};
  late final StreamSubscription<ChatMessage> _messageSubscription;
  bool _isLoading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _messageSubscription =
        Get.find<GlobalChatController>().messages.listen(_handleIncomingMessage);
    _loadConversations();
  }

  @override
  void dispose() {
    unawaited(_messageSubscription.cancel());
    super.dispose();
  }

  void _handleIncomingMessage(ChatMessage message) {
    final userId = Get.find<AuthController>().currentUser.value?.id;
    if (userId == null || userId.isEmpty) return;

    final String otherUserId;
    if (message.senderId == userId) {
      otherUserId = message.recipientId;
    } else if (message.recipientId == userId) {
      otherUserId = message.senderId;
    } else {
      return;
    }

    final key = (message.rideId, otherUserId);
    final previous = _latestMessages[key];
    if (previous != null && previous.timestamp.isAfter(message.timestamp)) return;
    _latestMessages[key] = message;

    final index = _conversations.indexWhere(
      (conversation) =>
          conversation.isWith(
            rideId: message.rideId,
            otherUserId: otherUserId,
          ) &&
          (conversation.driverId == userId ||
              conversation.passengerId == userId),
    );
    if (index == -1 || !mounted) return;

    setState(() {
      _conversations[index] = _conversations[index].copyWith(
        lastMessage: message.content,
        lastMessageAt: message.timestamp,
      );
    });
  }

  List<Conversation> _mergeLiveMessages(
    List<Conversation> conversations,
    String? userId,
  ) {
    if (userId == null || userId.isEmpty) return conversations;

    return conversations.map((conversation) {
      final String otherUserId;
      if (conversation.driverId == userId) {
        otherUserId = conversation.passengerId;
      } else if (conversation.passengerId == userId) {
        otherUserId = conversation.driverId;
      } else {
        return conversation;
      }

      final message = _latestMessages[(conversation.rideId, otherUserId)];
      if (message == null ||
          (conversation.lastMessageAt != null &&
              conversation.lastMessageAt!.isAfter(message.timestamp))) {
        return conversation;
      }
      return conversation.copyWith(
        lastMessage: message.content,
        lastMessageAt: message.timestamp,
      );
    }).toList();
  }

  Future<void> _loadConversations() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final data = await _chatService.getConversations();
      if (!mounted) return; // tela pode ter sido descartada ao trocar de aba
      final currentUserId = Get.find<AuthController>().currentUser.value?.id;
      final conversations = _mergeLiveMessages(data, currentUserId);
      setState(() {
        _conversations = conversations;
        _isLoading = false;
      });
      unawaited(_loadUnreadCounts(conversations));
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString().replaceAll('Exception: ', '');
        _isLoading = false;
      });
    }
  }

  Future<void> _loadUnreadCounts(List<Conversation> conversations) async {
    final userId = Get.find<AuthController>().currentUser.value?.id;
    if (userId == null || userId.isEmpty) return;

    final chatController = Get.find<GlobalChatController>();
    final historyRequests = <String, Future<List<ChatMessage>>>{};
    await Future.wait(conversations.map((conversation) async {
      final otherUserId = conversation.driverId == userId
          ? conversation.passengerId
          : conversation.driverId;
      try {
        final messages = await historyRequests.putIfAbsent(
          conversation.rideId,
          () => _chatService.getHistory(conversation.rideId),
        );
        chatController.syncUnreadMessages(
          rideId: conversation.rideId,
          otherUserId: otherUserId,
          messages: messages,
        );
      } catch (error) {
        debugPrint(
          'Falha ao carregar não lidas da carona ${conversation.rideId}: $error',
        );
      }
    }));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Conversas',
          style: TextStyle(fontWeight: FontWeight.bold, color: Colors.black),
        ),
        centerTitle: true,
        backgroundColor: Colors.white,
        elevation: 0,
      ),
      backgroundColor: Colors.white,
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? _ErrorState(error: _error!, onRetry: _loadConversations)
              : _conversations.isEmpty
                  ? _EmptyState()
                  : RefreshIndicator(
                      onRefresh: _loadConversations,
                      child: ListView.separated(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        itemCount: _conversations.length,
                        separatorBuilder: (_, __) =>
                            Divider(height: 1, color: Colors.grey.shade200),
                        itemBuilder: (_, i) => _ConversationTile(
                          conversation: _conversations[i],
                          onReturn: _loadConversations,
                        ),
                      ),
                    ),
    );
  }
}

class _ConversationTile extends StatelessWidget {
  const _ConversationTile({required this.conversation, required this.onReturn});
  final Conversation conversation;
  final VoidCallback onReturn;

  @override
  Widget build(BuildContext context) {
    final authController = Get.find<AuthController>();
    final currentUserId = authController.currentUser.value?.id ?? '';
    final chatController = Get.find<GlobalChatController>();
    final primaryColor = Theme.of(context).primaryColor;

    final isDriver = conversation.driverId == currentUserId;
    final otherName =
        isDriver ? conversation.passengerName : conversation.driverName;
    final otherId =
        isDriver ? conversation.passengerId : conversation.driverId;
    // Rótulo descreve o OUTRO participante (cujo nome é exibido)
    final roleLabel = isDriver ? 'Passageiro' : 'Motorista';

    return ListTile(
      contentPadding:
          const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      leading: CircleAvatar(
        radius: 26,
        backgroundColor: primaryColor.withValues(alpha: 0.1),
        child: Text(
          otherName.isNotEmpty ? otherName[0].toUpperCase() : '?',
          style: TextStyle(
              color: primaryColor,
              fontWeight: FontWeight.bold,
              fontSize: 18),
        ),
      ),
      title: Row(
        children: [
          Expanded(
            child: Text(
              otherName,
              style: const TextStyle(
                  fontWeight: FontWeight.w600, fontSize: 15),
              overflow: TextOverflow.ellipsis,
            ),
          ),
          Container(
            padding:
                const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            decoration: BoxDecoration(
              color: primaryColor.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              roleLabel,
              style: TextStyle(
                  fontSize: 11,
                  color: primaryColor,
                  fontWeight: FontWeight.w500),
            ),
          ),
        ],
      ),
      subtitle: Padding(
        padding: const EdgeInsets.only(top: 4),
        child: Row(
          children: [
            if (conversation.isBlocked) ...[
              const Icon(Icons.lock_outline, size: 14, color: Colors.black45),
              const SizedBox(width: 4),
            ],
            Expanded(
              child: Text(
                conversation.isBlocked
                    ? 'Conversa encerrada'
                    : conversation.lastMessage ?? 'Conversa iniciada',
                style: const TextStyle(color: Colors.black54, fontSize: 13),
                overflow: TextOverflow.ellipsis,
                maxLines: 1,
              ),
            ),
          ],
        ),
      ),
      trailing: Obx(() {
        final count = chatController.unreadCountFor(
          rideId: conversation.rideId,
          otherUserId: otherId,
        );
        return count > 0 ? UnreadBadge(count: count) : const SizedBox.shrink();
      }),
      onTap: () => Get.to(() => ChatScreen(
            rideId: conversation.rideId,
            recipientId: otherId,
            recipientName: otherName,
          ))?.then((_) => onReturn()),
    );
  }
}

class _ErrorState extends StatelessWidget {
  const _ErrorState({required this.error, required this.onRetry});
  final String error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline, size: 48, color: Colors.redAccent),
            const SizedBox(height: 12),
            Text(error,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.black54)),
            const SizedBox(height: 16),
            TextButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh),
              label: const Text('Tentar novamente'),
            ),
          ],
        ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.chat_bubble_outline,
              size: 64, color: Colors.grey.shade300),
          const SizedBox(height: 16),
          const Text(
            'Nenhuma conversa ainda.\nQuando um motorista aceitar sua\nsolicitação, a conversa aparecerá aqui.',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.grey),
          ),
        ],
      ),
    );
  }
}
