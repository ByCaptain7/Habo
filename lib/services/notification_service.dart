import 'package:flutter/material.dart';
import 'package:habo/habits/habit.dart';
import 'package:habo/constants.dart';
import 'package:habo/model/habit_data.dart';
import 'package:habo/services/notification_gateway.dart';

/// Service responsible for managing habit notifications
///
/// Extracts notification functionality from HabitsManager to provide
/// a focused, testable service for notification operations.
class NotificationService {
  NotificationService({
    NotificationGateway gateway = const AwesomeNotificationGateway(),
    DateTime Function() clock = DateTime.now,
  }) : _gateway = gateway,
       _clock = clock;

  final NotificationGateway _gateway;
  final DateTime Function() _clock;

  /// Resets notifications for all provided habits
  ///
  /// Checks existing notifications and habit completion status
  /// to avoid duplicate notifications.
  void resetNotifications(List<Habit> habits) {
    _runInBackground(refreshHabitReminders(habits));
  }

  /// Same as [resetNotifications], but can be awaited.
  Future<void> refreshHabitReminders(List<Habit> habits) async {
    if (!_gateway.isSupported) return;

    final scheduled = await _gateway.listScheduled();
    final existingIds = scheduled.map((reminder) => reminder.id).toSet();

    for (final habit in habits) {
      final data = habit.habitData;
      if (!data.notification) continue;

      // Only schedule notification if not completed today
      if (_isCompletedToday(data) || existingIds.contains(data.id)) continue;

      await _scheduleDaily(data.id!, data.notTime, 'Habo', data.title);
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
    _runInBackground(_scheduleDaily(id, time, title, desc));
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

  Future<void> _scheduleDaily(
    int id,
    TimeOfDay time,
    String title,
    String desc,
  ) async {
    if (!_gateway.isSupported) return;

    await _gateway.schedule(
      ScheduledReminder(
        id: id,
        channelKey: habitChannelKey,
        title: title,
        body: desc,
        hour: time.hour,
        minute: time.minute,
        timeZone: await _gateway.libraryTimeZone(),
      ),
    );
  }

  /// Plans an existing reminder again, only on [date] or every day without it.
  Future<void> _replan(int id, {DateTime? date}) async {
    if (!_gateway.isSupported) return;

    for (final reminder in await _gateway.listScheduled()) {
      if (reminder.id == id) {
        await _gateway.schedule(
          reminder.replanned(
            timeZone: await _gateway.libraryTimeZone(),
            date: date,
          ),
        );
        return;
      }
    }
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
