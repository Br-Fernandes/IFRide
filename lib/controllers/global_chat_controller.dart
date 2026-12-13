import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:get/get.dart';
import 'package:if_ride/controllers/auth_controller.dart';
import 'package:if_ride/models/chat_message.dart';
import 'package:if_ride/services/chat_service.dart';

class GlobalChatController extends GetxController {
  GlobalChatController({this.mockMode = false});

  final bool mockMode;
  late final ChatService chatService = ChatService(mockMode: mockMode);

  final isConnected = false.obs;
  final connectionError = RxnString();
  final unreadCounts = <String, int>{}.obs;
  final _messages = StreamController<ChatMessage>.broadcast();
  final Map<String, Set<String>> _unreadMessageIds = {};
  final List<String> _activeConversations = [];

  Stream<ChatMessage> get messages => _messages.stream;

  int get totalUnreadCount =>
      unreadCounts.values.fold(0, (total, count) => total + count);

  int unreadCountFor({required String rideId, required String otherUserId}) =>
      unreadCounts[_conversationKey(rideId, otherUserId)] ?? 0;

  void syncUnreadMessages({
    required String rideId,
    required String otherUserId,
    required List<ChatMessage> messages,
  }) {
    final userId = Get.find<AuthController>().currentUser.value?.id;
    if (userId == null || userId.isEmpty) return;

    final key = _conversationKey(rideId, otherUserId);
    final ids = _unreadMessageIds.putIfAbsent(key, () => <String>{});
    final isActive = _activeConversations.contains(key);
    for (final message in messages) {
      if (message.rideId != rideId ||
          message.senderId != otherUserId ||
          message.recipientId != userId) {
        continue;
      }

      if (message.messageStatus.toUpperCase() == 'READ' || isActive) {
        ids.remove(message.id);
        if (isActive && message.messageStatus.toUpperCase() != 'READ') {
          unawaited(markMessageAsRead(message.id));
        }
      } else {
        ids.add(message.id);
      }
    }

    if (ids.isEmpty) {
      _unreadMessageIds.remove(key);
      unreadCounts.remove(key);
    } else {
      unreadCounts[key] = ids.length;
    }
  }

  String _conversationKey(String rideId, String otherUserId) =>
      '$rideId|$otherUserId';

  @override
  void onInit() {
    super.onInit();
    chatService.connect(
      onMessage: handleIncomingMessage,
      onConnected: () {
        isConnected.value = true;
        connectionError.value = null;
      },
      onError: (error) {
        isConnected.value = false;
        connectionError.value = error;
      },
    );
  }

  @override
  void onClose() {
    chatService.disconnect();
    _messages.close();
    super.onClose();
  }

  void handleIncomingMessage(ChatMessage message) {
    if (_messages.isClosed) return;
    _messages.add(message);

    final userId = Get.find<AuthController>().currentUser.value?.id;
    if (userId == null ||
        userId.isEmpty ||
        message.recipientId != userId ||
        message.senderId == userId ||
        message.messageStatus.toUpperCase() == 'READ') {
      return;
    }

    final key = _conversationKey(message.rideId, message.senderId);
    if (_activeConversations.isNotEmpty &&
        _activeConversations.last == key) {
      unawaited(_markAsRead(message));
      return;
    }

    final ids = _unreadMessageIds.putIfAbsent(key, () => <String>{});
    ids.add(message.id);
    unreadCounts[key] = ids.length;
  }

  void openConversation({required String rideId, required String otherUserId}) {
    final key = _conversationKey(rideId, otherUserId);
    _activeConversations.remove(key);
    _activeConversations.add(key);

    final unreadIds = _unreadMessageIds.remove(key);
    unreadCounts.remove(key);
    if (unreadIds != null) {
      for (final id in unreadIds) {
        unawaited(markMessageAsRead(id));
      }
    }
  }

  void closeConversation({required String rideId, required String otherUserId}) {
    _activeConversations.remove(_conversationKey(rideId, otherUserId));
  }

  Future<void> _markAsRead(ChatMessage message) async {
    final key = _conversationKey(message.rideId, message.senderId);
    _unreadMessageIds[key]?.remove(message.id);
    if (_unreadMessageIds[key]?.isEmpty ?? false) {
      _unreadMessageIds.remove(key);
      unreadCounts.remove(key);
    } else if (_unreadMessageIds.containsKey(key)) {
      unreadCounts[key] = _unreadMessageIds[key]!.length;
    }
    await markMessageAsRead(message.id);
  }

  Future<void> markMessageAsRead(String messageId) async {
    try {
      await chatService.markAsRead(messageId);
    } catch (error) {
      debugPrint('Falha ao marcar mensagem como lida: $error');
    }
  }
}
