class NotificationModel {
  const NotificationModel({
    required this.id,
    required this.category,
    required this.eventKey,
    required this.title,
    required this.body,
    required this.resourceType,
    required this.resourceId,
    required this.createdAt,
    required this.isRead,
  });

  factory NotificationModel.fromJson(Map<String, dynamic> json) {
    return NotificationModel(
      id: json['id'] as String,
      category: json['category'] as String,
      eventKey: json['eventKey'] as String,
      title: json['title'] as String,
      body: json['body'] as String,
      resourceType: json['resourceType'] as String?,
      resourceId: json['resourceId'] as String?,
      createdAt: DateTime.parse(json['createdAt'] as String),
      isRead: json['isRead'] as bool,
    );
  }

  final String id;
  final String category;
  final String eventKey;
  final String title;
  final String body;
  final String? resourceType;
  final String? resourceId;
  final DateTime createdAt;
  final bool isRead;
}

class NotificationPreferenceModel {
  const NotificationPreferenceModel({
    required this.category,
    required this.pushEnabled,
  });

  factory NotificationPreferenceModel.fromJson(Map<String, dynamic> json) =>
      NotificationPreferenceModel(
        category: json['category'] as String,
        pushEnabled: json['pushEnabled'] as bool,
      );

  final String category;
  final bool pushEnabled;
}
