import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:if_ride/controllers/auth_controller.dart';
import 'package:if_ride/controllers/global_chat_controller.dart';
import 'package:if_ride/models/chat_message.dart';
import 'package:if_ride/models/conversation.dart';
import 'package:if_ride/models/user.dart';
import 'package:if_ride/services/chat_service.dart';

void main() {
  setUp(() {
    Get.reset();
    FlutterSecureStorage.setMockInitialValues({});
    Get.put(AuthController());
    Get.find<AuthController>().currentUser.value = User(
      id: 'user-1',
      name: 'Usuário',
      email: 'user@example.com',
      role: 'PASSENGER',
    );
    Get.put(
      GlobalChatController(
        mockMode: true,
        chatService: _FakeChatService([
          _conversation(rideId: 'ride-1', unreadCount: 3),
          _conversation(
            id: 'conversation-2',
            rideId: 'ride-2',
            driverId: 'another-driver',
            unreadCount: 0,
          ),
        ]),
      ),
    );
  });

  tearDown(Get.reset);

  test('tracks each incoming event once and ignores sent-message echoes', () {
    final controller = Get.find<GlobalChatController>();
    final incoming = _message(
      id: 'message-1',
      senderId: 'other-user',
      recipientId: 'user-1',
    );

    controller.handleIncomingMessage(incoming);
    controller.handleIncomingMessage(incoming);
    controller.handleIncomingMessage(_message(
      id: 'message-2',
      senderId: 'user-1',
      recipientId: 'other-user',
    ));

    expect(
      controller.unreadCountFor(rideId: 'ride-1', otherUserId: 'other-user'),
      1,
    );
    expect(controller.totalUnreadCount, 1);
  });

  test('keeps unread counts separate for different conversations', () {
    final controller = Get.find<GlobalChatController>();

    controller.handleIncomingMessage(_message(
      id: 'message-1',
      senderId: 'other-user',
      recipientId: 'user-1',
    ));
    controller.handleIncomingMessage(_message(
      id: 'message-2',
      rideId: 'ride-2',
      senderId: 'other-user',
      recipientId: 'user-1',
    ));

    expect(controller.totalUnreadCount, 2);
    expect(
      controller.unreadCountFor(rideId: 'ride-1', otherUserId: 'other-user'),
      1,
    );
    expect(
      controller.unreadCountFor(rideId: 'ride-2', otherUserId: 'other-user'),
      1,
    );
  });

  test('loads backend unread counts and adds new websocket events once', () async {
    final controller = Get.find<GlobalChatController>();
    await controller.loadConversations();

    expect(
      controller.unreadCountFor(rideId: 'ride-1', otherUserId: 'other-user'),
      3,
    );
    expect(controller.totalUnreadCount, 3);

    final incoming = _message(
      id: 'message-1',
      senderId: 'other-user',
      recipientId: 'user-1',
    );
    controller.handleIncomingMessage(incoming);
    controller.handleIncomingMessage(incoming);

    expect(
      controller.unreadCountFor(rideId: 'ride-1', otherUserId: 'other-user'),
      4,
    );
    expect(controller.totalUnreadCount, 4);
  });

  test('clears a conversation badge when the conversation is opened', () {
    final controller = Get.find<GlobalChatController>();
    controller.handleIncomingMessage(_message(
      id: 'message-1',
      senderId: 'other-user',
      recipientId: 'user-1',
    ));

    controller.openConversation(rideId: 'ride-1', otherUserId: 'other-user');

    expect(controller.totalUnreadCount, 0);
    expect(
      controller.unreadCountFor(rideId: 'ride-1', otherUserId: 'other-user'),
      0,
    );
  });
}

Conversation _conversation({
  String id = 'conversation-1',
  String rideId = 'ride-1',
  String driverId = 'user-1',
  int unreadCount = 0,
}) {
  return Conversation(
    id: id,
    rideId: rideId,
    driverId: driverId,
    driverName: 'Usuário',
    passengerId: 'other-user',
    passengerName: 'Outro usuário',
    createdAt: DateTime(2026, 12, 1),
    unreadCount: unreadCount,
  );
}

class _FakeChatService extends ChatService {
  _FakeChatService(this.conversations) : super(mockMode: true);

  final List<Conversation> conversations;

  @override
  Future<List<Conversation>> getConversations() async => conversations;
}

ChatMessage _message({
  required String id,
  String rideId = 'ride-1',
  required String senderId,
  required String recipientId,
  String messageStatus = 'SENT',
}) {
  return ChatMessage(
    id: id,
    rideId: rideId,
    senderId: senderId,
    senderName: 'Outro usuário',
    recipientId: recipientId,
    content: 'Mensagem',
    messageStatus: messageStatus,
    timestamp: DateTime(2026, 12, 1),
  );
}
