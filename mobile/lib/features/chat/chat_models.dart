class ConversationModel {
  const ConversationModel({
    required this.id,
    required this.candidateUserId,
    required this.jobId,
    required this.applicationId,
    required this.createdAt,
    required this.jobTitle,
    required this.companyName,
    required this.candidateName,
    required this.isReadOnly,
    required this.unreadCount,
    this.peerLastReadMessageId,
    this.peerLastReadAt,
  });

  factory ConversationModel.fromJson(Map<String, dynamic> json) {
    final peerLastReadAtRaw = json['peerLastReadAt'] as String?;
    return ConversationModel(
      id: json['id'] as String,
      candidateUserId: json['candidateUserId'] as String,
      jobId: json['jobId'] as String,
      applicationId: json['applicationId'] as String?,
      createdAt: DateTime.parse(json['createdAt'] as String),
      jobTitle: json['jobTitle'] as String,
      companyName: json['companyName'] as String,
      candidateName: json['candidateName'] as String,
      isReadOnly: json['isReadOnly'] as bool? ?? false,
      unreadCount: (json['unreadCount'] as num?)?.toInt() ?? 0,
      peerLastReadMessageId: json['peerLastReadMessageId'] as String?,
      peerLastReadAt: peerLastReadAtRaw == null
          ? null
          : DateTime.parse(peerLastReadAtRaw),
    );
  }

  final String id;
  final String candidateUserId;
  final String jobId;
  final String? applicationId;
  final DateTime createdAt;
  final String jobTitle;
  final String companyName;
  final String candidateName;
  final bool isReadOnly;
  final int unreadCount;
  final String? peerLastReadMessageId;
  final DateTime? peerLastReadAt;
}

class ChatMessageReplyModel {
  const ChatMessageReplyModel({
    required this.id,
    required this.senderUserId,
    required this.text,
    this.isRecalled = false,
  });

  factory ChatMessageReplyModel.fromJson(Map<String, dynamic> json) {
    return ChatMessageReplyModel(
      id: json['id'] as String,
      senderUserId: json['senderUserId'] as String,
      text: json['text'] as String? ?? '',
      isRecalled: json['isRecalled'] as bool? ?? false,
    );
  }

  final String id;
  final String senderUserId;
  final String text;
  final bool isRecalled;
}

class ChatMessageModel {
  const ChatMessageModel({
    required this.id,
    required this.conversationId,
    required this.senderUserId,
    required this.text,
    required this.createdAt,
    this.isRecalled = false,
    this.recalledAt,
    this.replyToMessageId,
    this.replyTo,
  });

  factory ChatMessageModel.fromJson(Map<String, dynamic> json) {
    final recalledAtRaw = json['recalledAt'] as String?;
    final replyToRaw = json['replyTo'];
    return ChatMessageModel(
      id: json['id'] as String,
      conversationId: json['conversationId'] as String,
      senderUserId: json['senderUserId'] as String,
      text: json['text'] as String? ?? '',
      createdAt: DateTime.parse(json['createdAt'] as String),
      isRecalled: json['isRecalled'] as bool? ?? false,
      recalledAt: recalledAtRaw == null ? null : DateTime.parse(recalledAtRaw),
      replyToMessageId: json['replyToMessageId'] as String?,
      replyTo: replyToRaw is Map
          ? ChatMessageReplyModel.fromJson(
              Map<String, dynamic>.from(replyToRaw),
            )
          : null,
    );
  }

  final String id;
  final String conversationId;
  final String senderUserId;
  final String text;
  final DateTime createdAt;
  final bool isRecalled;
  final DateTime? recalledAt;
  final String? replyToMessageId;
  final ChatMessageReplyModel? replyTo;
}

class ChatReadReceipt {
  const ChatReadReceipt({
    required this.conversationId,
    required this.readerUserId,
    required this.lastReadMessageId,
    required this.lastReadAt,
  });

  factory ChatReadReceipt.fromJson(Map<String, dynamic> json) {
    return ChatReadReceipt(
      conversationId: json['conversationId'] as String,
      readerUserId: json['readerUserId'] as String,
      lastReadMessageId: json['lastReadMessageId'] as String,
      lastReadAt: DateTime.parse(json['lastReadAt'] as String),
    );
  }

  final String conversationId;
  final String readerUserId;
  final String lastReadMessageId;
  final DateTime lastReadAt;
}

class ChatMessagePage {
  const ChatMessagePage({required this.messages, required this.nextCursor});

  factory ChatMessagePage.fromApi({
    required List<Map<String, dynamic>> items,
    required Map<String, dynamic> meta,
  }) => ChatMessagePage(
    messages: items.map(ChatMessageModel.fromJson).toList(growable: false),
    nextCursor: meta['nextCursor'] as String?,
  );

  final List<ChatMessageModel> messages;
  final String? nextCursor;
}
