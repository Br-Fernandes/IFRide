class Conversation {
  final String id;
  final String rideId;
  final String driverId;
  final String driverName;
  final String passengerId;
  final String passengerName;
  final String? lastMessage;
  final DateTime? lastMessageAt;
  final DateTime createdAt;
  // A API bloqueia as conversas quando a carona é finalizada
  final bool isBlocked;
  final int unreadCount;

  const Conversation({
    required this.id,
    required this.rideId,
    required this.driverId,
    required this.driverName,
    required this.passengerId,
    required this.passengerName,
    this.lastMessage,
    this.lastMessageAt,
    required this.createdAt,
    this.isBlocked = false,
    this.unreadCount = 0,
  });

  /// Indica se esta é a conversa da carona [rideId] com o usuário [otherUserId].
  bool isWith({required String rideId, required String otherUserId}) {
    return this.rideId == rideId &&
        (driverId == otherUserId || passengerId == otherUserId);
  }

  Conversation copyWith({
    String? lastMessage,
    DateTime? lastMessageAt,
    int? unreadCount,
  }) {
    return Conversation(
      id: id,
      rideId: rideId,
      driverId: driverId,
      driverName: driverName,
      passengerId: passengerId,
      passengerName: passengerName,
      lastMessage: lastMessage ?? this.lastMessage,
      lastMessageAt: lastMessageAt ?? this.lastMessageAt,
      createdAt: createdAt,
      isBlocked: isBlocked,
      unreadCount: unreadCount ?? this.unreadCount,
    );
  }

  factory Conversation.fromJson(Map<String, dynamic> json) {
    return Conversation(
      id: json['id'] as String,
      rideId: json['rideId'] as String,
      driverId: json['driverId'] as String,
      driverName: json['driverName'] as String,
      passengerId: json['passengerId'] as String,
      passengerName: json['passengerName'] as String,
      lastMessage: json['lastMessage'] as String?,
      lastMessageAt: json['lastMessageAt'] != null
          ? DateTime.parse(json['lastMessageAt'] as String).toLocal()
          : null,
      createdAt: json['createdAt'] != null
          ? DateTime.parse(json['createdAt'] as String).toLocal()
          : DateTime.now(),
      // O Jackson pode serializar o boolean do record como 'isBlocked' ou 'blocked'
      isBlocked: (json['isBlocked'] ?? json['blocked']) == true,
      unreadCount: (json['unreadCount'] as num?)?.toInt() ?? 0,
    );
  }
}
