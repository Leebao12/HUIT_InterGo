import 'package:flutter_test/flutter_test.dart';
import 'package:interngo_mobile/features/notifications/notification_models.dart';

void main() {
  test('NotificationModel and NotificationPreferenceModel parse JOB_ALERT', () {
    final notification = NotificationModel.fromJson({
      'id': 'notif-1',
      'category': 'JOB_ALERT',
      'eventKey': 'JOB_ALERT_MATCHED',
      'title': 'Việc làm mới phù hợp với bạn',
      'body': 'Flutter Intern tại InternGo',
      'resourceType': 'JOB',
      'resourceId': 'job-123',
      'createdAt': '2026-11-28T03:00:00.000Z',
      'isRead': false,
    });
    expect(notification.category, 'JOB_ALERT');
    expect(notification.resourceType, 'JOB');
    expect(notification.resourceId, 'job-123');

    final pref = NotificationPreferenceModel.fromJson({
      'category': 'JOB_ALERT',
      'pushEnabled': true,
    });
    expect(pref.category, 'JOB_ALERT');
    expect(pref.pushEnabled, isTrue);
  });
}
