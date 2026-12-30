import 'package:flutter/material.dart';
import 'package:habo/services/device_time_zone_provider.dart';
import 'package:habo/services/notification_gateway.dart';

/// Manages the general "check your habits" reminder shown once a day.
class AppReminderService {
  AppReminderService({
    NotificationGateway gateway = const AwesomeNotificationGateway(),
    DeviceTimeZoneProvider? timeZoneProvider,
  }) : _gateway = gateway,
       _timeZoneProvider = timeZoneProvider ?? DeviceTimeZoneProvider();

  /// Habit reminders use the habit id, which starts from 1.
  static const reminderId = 0;

  final NotificationGateway _gateway;
  final DeviceTimeZoneProvider _timeZoneProvider;

  /// Plans the reminder when it is missing or belongs to another time zone.
  ///
  /// [body] is a function because the translations may not be loaded yet when
  /// no reminder has to be planned.
  Future<void> refresh(TimeOfDay time, {required String Function() body}) {
    return _guard(() async {
      final deviceZone = await _timeZoneProvider.currentTimeZone();

      for (final reminder in await _gateway.listScheduled()) {
        if (reminder.id == reminderId &&
            !hasTimeZoneChanged(
              scheduled: reminder.timeZone,
              current: deviceZone,
            )) {
          return;
        }
      }

      await _schedule(time, body(), deviceZone);
    });
  }

  /// Plans the reminder at [time], replacing the current one.
  Future<void> schedule(TimeOfDay time, {required String Function() body}) {
    return _guard(() async {
      await _schedule(time, body(), await _timeZoneProvider.currentTimeZone());
    });
  }

  /// Turns the reminder off.
  Future<void> cancel() => _guard(() => _gateway.cancel(reminderId));

  Future<void> _schedule(TimeOfDay time, String body, String? zone) async {
    await _gateway.schedule(
      ScheduledReminder(
        id: reminderId,
        channelKey: appChannelKey,
        title: 'Habo',
        body: body,
        hour: time.hour,
        minute: time.minute,
        timeZone: zone ?? await _gateway.libraryTimeZone(),
      ),
    );
  }

  /// A failing reminder must never break the screen that asked for it.
  Future<void> _guard(Future<void> Function() work) async {
    if (!_gateway.isSupported) return;
    try {
      await work();
    } catch (e) {
      debugPrint('Error updating the daily reminder: $e');
    }
  }
}
