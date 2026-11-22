import 'package:flutter_test/flutter_test.dart';
import 'package:if_ride/models/chat_message.dart';

ChatMessage _msg({
  String rideId = 'ride-1',
  required String senderId,
  required String recipientId,
}) {
  return ChatMessage(
    id: '$senderId-$recipientId',
    rideId: rideId,
    senderId: senderId,
    senderName: 'Nome',
    recipientId: recipientId,
    content: 'oi',
    messageStatus: 'SENT',
    timestamp: DateTime(2026, 11, 22),
  );
}

void main() {
  group('ChatMessage.fromJson', () {
    test('lê o formato do ChatMessageDTO da API', () {
      final msg = ChatMessage.fromJson({
        'id': 'm1',
        'rideId': 'ride-1',
        'senderId': 'driver-1',
        'senderName': 'João',
        'recipientId': 'passenger-1',
        'content': 'Olá',
        'messageStatus': 'SENT',
        'createdAt': '2026-11-22T10:00:00Z',
      });
      expect(msg.senderId, 'driver-1');
      expect(msg.recipientId, 'passenger-1');
      expect(msg.timestamp.toUtc(), DateTime.utc(2026, 11, 22, 10));
    });
  });

  group('belongsToConversation', () {
    // Visão do motorista: conversa aberta com passenger-1
    bool inChatWithP1(ChatMessage m) =>
        m.belongsToConversation(rideId: 'ride-1', otherUserId: 'passenger-1');

    test('inclui mensagens enviadas e recebidas com o outro participante', () {
      expect(inChatWithP1(_msg(senderId: 'driver-1', recipientId: 'passenger-1')), isTrue);
      expect(inChatWithP1(_msg(senderId: 'passenger-1', recipientId: 'driver-1')), isTrue);
    });

    test('exclui conversas com outros passageiros da mesma carona', () {
      expect(inChatWithP1(_msg(senderId: 'driver-1', recipientId: 'passenger-2')), isFalse);
      expect(inChatWithP1(_msg(senderId: 'passenger-2', recipientId: 'driver-1')), isFalse);
    });

    test('exclui mensagens de outra carona com a mesma pessoa', () {
      expect(
        inChatWithP1(_msg(rideId: 'ride-2', senderId: 'passenger-1', recipientId: 'driver-1')),
        isFalse,
      );
    });
  });
}
