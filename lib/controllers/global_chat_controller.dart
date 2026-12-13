import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:get/get.dart';
import 'package:if_ride/controllers/auth_controller.dart';
import 'package:if_ride/models/chat_message.dart';
import 'package:if_ride/models/conversation.dart';
import 'package:if_ride/services/chat_service.dart';

class GlobalChatController extends GetxController {
  GlobalChatController({this.mockMode = false, ChatService? chatService})
      : chatService = chatService ?? ChatService(mockMode: mockMode);

  final bool mockMode;
  final ChatService chatService;

  final isConnected = false.obs;
  final connectionError = RxnString();
  final unreadCounts = <String, int>{}.obs;
  final conversations = <Conversation>[].obs;
  final isLoadingConversations = false.obs;
  final conversationsError = RxnString();
  final _messages = StreamController<ChatMessage>.broadcast();
  final Map<String, Set<String>> _unreadMessageIds = {};
  final List<String> _activeConversations = [];
  final Map<(String, String), ChatMessage> _latestMessages = {};
  Future<void>? _conversationsRequest;

  Stream<ChatMessage> get messages => _messages.stream;

  int get totalUnreadCount =>
      unreadCounts.values.fold(0, (total, count) => total + count);

  int unreadCountFor({required String rideId, required String otherUserId}) =>
      unreadCounts[_conversationKey(rideId, otherUserId)] ?? 0;

  Future<void> loadConversations() {
    final pendingRequest = _conversationsRequest;
    if (pendingRequest != null) return pendingRequest;

    final request = _fetchConversations();
    _conversationsRequest = request;
    return request.whenComplete(() {
      if (identical(_conversationsRequest, request)) {
        _conversationsRequest = null;
      }
    });
  }

  Future<void> _fetchConversations() async {
    final userId = Get.find<AuthController>().currentUser.value?.id;
    if (userId == null || userId.isEmpty) return;

    isLoadingConversations.value = true;
    conversationsError.value = null;
    try {
      final result = await chatService.getConversations();
      if (Get.find<AuthController>().currentUser.value?.id != userId) return;

      final updatedConversations = result.map((conversation) {
        final otherUserId = conversation.driverId == userId
            ? conversation.passengerId
            : conversation.driverId;
        final latest = _latestMessages[(conversation.rideId, otherUserId)];
        if (latest == null ||
            (conversation.lastMessageAt != null &&
                conversation.lastMessageAt!.isAfter(latest.timestamp))) {
          return conversation;
        }
        return conversation.copyWith(
          lastMessage: latest.content,
          lastMessageAt: latest.timestamp,
        );
      }).toList();
      conversations.assignAll(updatedConversations);

      final counts = <String, int>{};
      for (final conversation in updatedConversations) {
        final String otherUserId;
        if (conversation.driverId == userId) {
          otherUserId = conversation.passengerId;
        } else if (conversation.passengerId == userId) {
          otherUserId = conversation.driverId;
        } else {
          continue;
        }

        final key = _conversationKey(conversation.rideId, otherUserId);
        if (conversation.unreadCount > 0 &&
            !_activeConversations.contains(key)) {
          counts[key] = conversation.unreadCount;
        }
      }
      unreadCounts.assignAll(counts);
    } catch (error) {
      conversationsError.value =
          error.toString().replaceAll('Exception: ', '');
    } finally {
      isLoadingConversations.value = false;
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
    if (userId != null && userId.isNotEmpty) {
      _updateConversationPreview(message, userId);
    }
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
    if (ids.add(message.id)) {
      unreadCounts[key] = (unreadCounts[key] ?? 0) + 1;
    }
  }

  void _updateConversationPreview(ChatMessage message, String userId) {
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
    if (previous != null && previous.timestamp.isAfter(message.timestamp)) {
      return;
    }
    _latestMessages[key] = message;

    final index = conversations.indexWhere(
      (conversation) =>
          conversation.rideId == message.rideId &&
          (conversation.driverId == userId ||
              conversation.passengerId == userId) &&
          conversation.isWith(
            rideId: message.rideId,
            otherUserId: otherUserId,
          ),
    );
    if (index == -1) return;

    final conversation = conversations[index];
    if (conversation.lastMessageAt != null &&
        conversation.lastMessageAt!.isAfter(message.timestamp)) {
      return;
    }

    conversations[index] = conversation.copyWith(
      lastMessage: message.content,
      lastMessageAt: message.timestamp,
    );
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
