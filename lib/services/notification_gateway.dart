import 'package:awesome_notifications/awesome_notifications.dart';
import 'package:habo/notifications.dart' as notifications;

/// Channel used by the reminders of individual habits.
const habitChannelKey = 'habit_notifications_habo';

/// Channel used by the general daily reminder.
const appChannelKey = 'app_notifications_habo';

/// A reminder as Habo sees it, independent of the notification library.
class ScheduledReminder {
  const ScheduledReminder({
    required this.id,
    required this.channelKey,
    required this.title,
    required this.body,
    required this.hour,
    required this.minute,
    required this.timeZone,
    this.date,
  });

  final int id;
  final String channelKey;
  final String title;
  final String body;
  final int hour;
  final int minute;

  /// Zone in which [hour] and [minute] are interpreted.
  final String timeZone;

  /// The only day the reminder fires on, or null when it fires every day.
  final DateTime? date;

  /// The same reminder planned for [date] in [timeZone].
  ScheduledReminder replanned({required String timeZone, DateTime? date}) {
    return ScheduledReminder(
      id: id,
      channelKey: channelKey,
      title: title,
      body: body,
      hour: hour,
      minute: minute,
      timeZone: timeZone,
      date: date,
    );
  }
}

/// The part of the notification library that Habo needs.
///
/// Services depend on this interface instead of the plugin, so their rules can
/// be tested on a computer where the plugin is not available.
abstract class NotificationGateway {
  bool get isSupported;

  Future<bool> isAllowed();

  /// The zone reported by the notification library.
  Future<String> libraryTimeZone();

  Future<List<ScheduledReminder>> listScheduled();

  /// Plans [reminder]. A reminder with the same id is replaced.
  Future<void> schedule(ScheduledReminder reminder);

  Future<void> cancel(int id);
}

/// [NotificationGateway] backed by awesome_notifications.
class AwesomeNotificationGateway implements NotificationGateway {
  const AwesomeNotificationGateway();

  @override
  bool get isSupported => notifications.platformSupportsNotifications();

  @override
  Future<bool> isAllowed() => AwesomeNotifications().isNotificationAllowed();

  @override
  Future<String> libraryTimeZone() =>
      AwesomeNotifications().getLocalTimeZoneIdentifier();

  @override
  Future<List<ScheduledReminder>> listScheduled() async {
    final scheduled = await AwesomeNotifications().listScheduledNotifications();
    final reminders = <ScheduledReminder>[];

    for (final notification in scheduled) {
      final content = notification.content;
      final id = content?.id;
      final schedule = notification.schedule;
      if (content == null || id == null || schedule is! NotificationCalendar) {
        continue;
      }

      final year = schedule.year;
      final month = schedule.month;
      final day = schedule.day;

      reminders.add(
        ScheduledReminder(
          id: id,
          channelKey: content.channelKey ?? habitChannelKey,
          title: content.title ?? 'Habo',
          body: content.body ?? '',
          hour: schedule.hour ?? 0,
          minute: schedule.minute ?? 0,
          timeZone: schedule.timeZone,
          date: year != null && month != null && day != null
              ? DateTime(year, month, day)
              : null,
        ),
      );
    }

    return reminders;
  }

  @override
  Future<void> schedule(ScheduledReminder reminder) async {
    await AwesomeNotifications().createNotification(
      content: NotificationContent(
        id: reminder.id,
        channelKey: reminder.channelKey,
        title: reminder.title,
        body: reminder.body,
        wakeUpScreen: true,
        criticalAlert: true,
        category: NotificationCategory.Reminder,
      ),
      schedule: NotificationCalendar(
        year: reminder.date?.year,
        month: reminder.date?.month,
        day: reminder.date?.day,
        hour: reminder.hour,
        minute: reminder.minute,
        second: 0,
        millisecond: 0,
        repeats: true,
        preciseAlarm: true,
        timeZone: reminder.timeZone,
      ),
    );
  }

  @override
  Future<void> cancel(int id) => AwesomeNotifications().cancel(id);
}
