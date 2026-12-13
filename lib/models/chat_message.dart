class ChatMessage {
  final String id;
  final String rideId;
  final String senderId;
  final String senderName;
  final String recipientId;
  final String content;
  final String messageStatus;
  final DateTime timestamp;

  const ChatMessage({
    required this.id,
    required this.rideId,
    required this.senderId,
    required this.senderName,
    required this.recipientId,
    required this.content,
    required this.messageStatus,
    required this.timestamp,
  });

  /// Indica se a mensagem faz parte da conversa privada com [otherUserId]
  /// na carona [rideId]. O usuário logado é sempre o remetente ou o
  /// destinatário (a API só devolve mensagens dele), então basta checar o outro lado.
  bool belongsToConversation({required String rideId, required String otherUserId}) {
    return this.rideId == rideId &&
        (senderId == otherUserId || recipientId == otherUserId);
  }

  factory ChatMessage.fromJson(Map<String, dynamic> json) {
    return ChatMessage(
      id: json['id'] as String,
      rideId: json['rideId'] as String,
      senderId: json['senderId'] as String,
      senderName: json['senderName'] as String,
      recipientId: json['recipientId'] as String,
      content: json['content'] as String,
      messageStatus: json['messageStatus'] as String? ?? 'SENT',
      timestamp: json['createdAt'] != null
          ? DateTime.parse(json['createdAt'] as String).toLocal()
          : DateTime.now(),
    );
  }
}
