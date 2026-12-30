import 'package:flutter_test/flutter_test.dart';
import 'package:habo/services/reminder_refresher.dart';

import '../mocks/fake_notification_gateway.dart';

void main() {
  group('ReminderRefresher', () {
    test('KK-2: refreshes the reminders when the app is resumed', () async {
      var refreshes = 0;
      final refresher = ReminderRefresher(
        gateway: FakeNotificationGateway(),
        onRefresh: () => refreshes++,
      );

      await refresher.onResumed();

      expect(refreshes, 1);
    });

    test('does not refresh without the notification permission', () async {
      var refreshes = 0;
      final refresher = ReminderRefresher(
        gateway: FakeNotificationGateway(allowed: false),
        onRefresh: () => refreshes++,
      );

      await refresher.onResumed();

      expect(refreshes, 0);
    });

    test('does not refresh on a platform without notifications', () async {
      var refreshes = 0;
      final refresher = ReminderRefresher(
        gateway: FakeNotificationGateway(isSupported: false),
        onRefresh: () => refreshes++,
      );

      await refresher.onResumed();

      expect(refreshes, 0);
    });

    test('KK-7: a failing refresh does not break the app', () async {
      final refresher = ReminderRefresher(
        gateway: FakeNotificationGateway(),
        onRefresh: () => throw StateError('refresh failed'),
      );

      await expectLater(refresher.onResumed(), completes);
    });
  });
}
