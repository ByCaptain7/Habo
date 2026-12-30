import 'package:flutter/foundation.dart';
import 'package:habo/services/notification_gateway.dart';

/// Checks the reminders again when the user comes back to Habo.
///
/// The time zone can change while the app waits in the background, and in that
/// case the start-up check does not run again.
class ReminderRefresher {
  const ReminderRefresher({
    required VoidCallback onRefresh,
    NotificationGateway gateway = const AwesomeNotificationGateway(),
  }) : _onRefresh = onRefresh,
       _gateway = gateway;

  final VoidCallback _onRefresh;
  final NotificationGateway _gateway;

  /// Call when the app returns to the foreground.
  Future<void> onResumed() async {
    if (!_gateway.isSupported) return;
    try {
      // Without permission the start-up dialog has to be answered first
      if (await _gateway.isAllowed()) _onRefresh();
    } catch (e) {
      debugPrint('Could not refresh the reminders: $e');
    }
  }
}
