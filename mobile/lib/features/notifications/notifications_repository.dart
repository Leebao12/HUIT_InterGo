import '../../core/network/api_client.dart';
import 'notification_models.dart';

class NotificationsRepository {
  const NotificationsRepository(this._api);

  final ApiClient _api;

  Future<List<NotificationModel>> notifications({
    required String token,
    int page = 1,
  }) async {
    final result = await _api.getList(
      'v1/notifications',
      idToken: token,
      queryParameters: {'page': page, 'pageSize': 30},
    );
    return result.items.map(NotificationModel.fromJson).toList(growable: false);
  }

  Future<int> unreadCount({required String token}) async {
    final result = await _api.getList(
      'v1/notifications',
      idToken: token,
      queryParameters: {'unreadOnly': 'true', 'page': 1, 'pageSize': 1},
    );
    final count = result.meta['unreadCount'] ?? result.meta['total'];
    return count is num ? count.toInt() : 0;
  }

  Future<void> markRead({
    required String token,
    required String notificationId,
  }) => _api.postEmpty('v1/notifications/$notificationId/read', idToken: token);

  Future<void> markAllRead({required String token}) =>
      _api.postEmpty('v1/notifications/read-all', idToken: token);

  Future<List<NotificationPreferenceModel>> preferences({
    required String token,
  }) async {
    final items = await _api.getItems(
      'v1/notification-preferences',
      idToken: token,
    );
    return items
        .map(NotificationPreferenceModel.fromJson)
        .toList(growable: false);
  }

  Future<List<NotificationPreferenceModel>> updatePreferences({
    required String token,
    required List<NotificationPreferenceModel> preferences,
  }) async {
    final items = await _api.putItems(
      'v1/notification-preferences',
      idToken: token,
      body: {
        'preferences': preferences
            .map(
              (item) => {
                'category': item.category,
                'pushEnabled': item.pushEnabled,
              },
            )
            .toList(growable: false),
      },
    );
    return items
        .map(NotificationPreferenceModel.fromJson)
        .toList(growable: false);
  }

  Future<void> registerDeviceToken({
    required String token,
    required String fcmToken,
  }) => _api.putEmpty(
    'v1/device-tokens',
    idToken: token,
    body: {'token': fcmToken, 'platform': 'ANDROID'},
  );

  Future<void> revokeDeviceToken({
    required String token,
    required String fcmToken,
  }) => _api.deleteEmpty(
    'v1/device-tokens',
    idToken: token,
    body: {'token': fcmToken, 'platform': 'ANDROID'},
  );
}
