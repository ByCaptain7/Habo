import 'package:flutter/material.dart';
import 'package:habo/habits/habit.dart';
import 'package:habo/constants.dart';
import 'package:habo/model/habit_data.dart';
import 'package:habo/services/device_time_zone_provider.dart';
import 'package:habo/services/notification_gateway.dart';

/// Service responsible for managing habit notifications
///
/// Extracts notification functionality from HabitsManager to provide
/// a focused, testable service for notification operations.
class NotificationService {
  NotificationService({
    NotificationGateway gateway = const AwesomeNotificationGateway(),
    DeviceTimeZoneProvider? timeZoneProvider,
    DateTime Function() clock = DateTime.now,
  }) : _gateway = gateway,
       _timeZoneProvider = timeZoneProvider ?? DeviceTimeZoneProvider(),
       _clock = clock;

  final NotificationGateway _gateway;
  final DeviceTimeZoneProvider _timeZoneProvider;
  final DateTime Function() _clock;

  /// Resets notifications for all provided habits
  ///
  /// Plans reminders that are missing and plans the existing ones again when
  /// the device moved to another time zone. All other reminders stay untouched
  /// to avoid duplicate notifications.
  void resetNotifications(List<Habit> habits) {
    _runInBackground(refreshHabitReminders(habits));
  }

  /// Same as [resetNotifications], but can be awaited.
  Future<void> refreshHabitReminders(List<Habit> habits) async {
    if (!_gateway.isSupported) return;

    final deviceZone = await _timeZoneProvider.currentTimeZone();
    final planned = {
      for (final reminder in await _gateway.listScheduled())
        reminder.id: reminder,
    };

    for (final habit in habits) {
      final data = habit.habitData;
      if (!data.notification || data.archived) continue;

      final existing = planned[data.id];
      final isCompletedToday = _isCompletedToday(data);

      if (existing == null) {
        // Completed habits get their reminder back on the next day
        if (isCompletedToday) continue;
      } else if (!hasTimeZoneChanged(
        scheduled: existing.timeZone,
        current: deviceZone,
      )) {
        continue;
      }

      try {
        await _schedule(
          data.id!,
          data.notTime,
          'Habo',
          data.title,
          // A completed habit must not remind again today
          date: isCompletedToday ? _tomorrow() : null,
        );
      } catch (e) {
        // One failing reminder must not stop the remaining ones
        debugPrint('Could not plan the reminder of habit ${data.id}: $e');
      }
    }
  }

  /// Removes notifications for all provided habits
  void removeNotifications(List<Habit> habits) {
    for (var element in habits) {
      disableHabitNotification(element.habitData.id!);
    }
  }

  /// Sets a notification for a specific habit
  void setHabitNotification(int id, TimeOfDay time, String title, String desc) {
    _runInBackground(_schedule(id, time, title, desc));
  }

  /// Disables notification for a specific habit
  void disableHabitNotification(int id) {
    if (!_gateway.isSupported) return;
    _runInBackground(_gateway.cancel(id));
  }

  /// Handles notification rescheduling when a habit event is added
  /// If a habit is marked as completed today, reschedule notification for tomorrow
  void handleHabitEventAdded(int habitId, DateTime eventDate, List event) {
    if (_isToday(eventDate) && event.isNotEmpty && event[0] == DayType.check) {
      _runInBackground(_replan(habitId, date: _tomorrow()));
    }
  }

  /// Handles notification rescheduling when a habit event is deleted
  /// If an event is deleted for today, reschedule notification for today
  void handleHabitEventDeleted(int habitId, DateTime eventDate) {
    if (_isToday(eventDate)) {
      _runInBackground(_replan(habitId));
    }
  }

  /// Plans a reminder, only on [date] or every day without it.
  Future<void> _schedule(
    int id,
    TimeOfDay time,
    String title,
    String desc, {
    DateTime? date,
  }) async {
    if (!_gateway.isSupported) return;

    await _gateway.schedule(
      ScheduledReminder(
        id: id,
        channelKey: habitChannelKey,
        title: title,
        body: desc,
        hour: time.hour,
        minute: time.minute,
        timeZone: await _currentTimeZone(),
        date: date,
      ),
    );
  }

  /// Plans an existing reminder again, only on [date] or every day without it.
  Future<void> _replan(int id, {DateTime? date}) async {
    if (!_gateway.isSupported) return;

    for (final reminder in await _gateway.listScheduled()) {
      if (reminder.id == id) {
        await _gateway.schedule(
          reminder.replanned(timeZone: await _currentTimeZone(), date: date),
        );
        return;
      }
    }
  }

  /// The device zone, or the one known to the library when it cannot be read.
  Future<String> _currentTimeZone() async {
    return await _timeZoneProvider.currentTimeZone() ??
        await _gateway.libraryTimeZone();
  }

  bool _isCompletedToday(HabitData data) {
    return data.events.entries.any(
      (entry) =>
          _isToday(entry.key) &&
          entry.value.isNotEmpty &&
          entry.value[0] == DayType.check,
    );
  }

  bool _isToday(DateTime date) => DateUtils.isSameDay(date, _clock());

  DateTime _tomorrow() {
    final now = _clock();
    return DateTime(now.year, now.month, now.day + 1);
  }

  /// Reminders must never crash the action that triggered them.
  void _runInBackground(Future<void> work) {
    work.catchError((Object error) {
      debugPrint('Error updating notifications: $error');
    });
  }
}
