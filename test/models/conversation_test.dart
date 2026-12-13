import 'package:flutter_test/flutter_test.dart';
import 'package:if_ride/models/conversation.dart';

Map<String, dynamic> _json({Map<String, dynamic> extra = const {}}) => {
      'id': 'c1',
      'rideId': 'ride-1',
      'driverId': 'driver-1',
      'driverName': 'João',
      'passengerId': 'passenger-1',
      'passengerName': 'Maria',
      'lastMessage': 'Até amanhã',
      'lastMessageAt': '2026-11-22T10:00:00Z',
      'createdAt': '2026-11-21T10:00:00Z',
      ...extra,
    };

void main() {
  group('Conversation.fromJson', () {
    test('lê unreadCount do ConversationDTO', () {
      expect(
        Conversation.fromJson(_json(extra: {'unreadCount': 3})).unreadCount,
        3,
      );
    });

    test('usa zero quando unreadCount não é informado', () {
      expect(Conversation.fromJson(_json()).unreadCount, 0);
    });

    test('lê isBlocked do ConversationDTO', () {
      expect(Conversation.fromJson(_json(extra: {'isBlocked': true})).isBlocked, isTrue);
    });

    test('aceita a variação blocked do Jackson', () {
      expect(Conversation.fromJson(_json(extra: {'blocked': true})).isBlocked, isTrue);
    });

    test('sem o campo, a conversa não está bloqueada', () {
      expect(Conversation.fromJson(_json()).isBlocked, isFalse);
    });
  });

  group('isWith', () {
    final conversation = Conversation.fromJson(_json());

    test('reconhece a conversa pelos dois lados', () {
      expect(conversation.isWith(rideId: 'ride-1', otherUserId: 'passenger-1'), isTrue);
      expect(conversation.isWith(rideId: 'ride-1', otherUserId: 'driver-1'), isTrue);
    });

    test('não confunde com outra carona ou outra pessoa', () {
      expect(conversation.isWith(rideId: 'ride-2', otherUserId: 'passenger-1'), isFalse);
      expect(conversation.isWith(rideId: 'ride-1', otherUserId: 'passenger-2'), isFalse);
    });
  });
}
