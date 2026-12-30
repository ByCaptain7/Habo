import 'dart:collection';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:habo/constants.dart';
import 'package:habo/habits/habit.dart';
import 'package:habo/model/habit_data.dart';
import 'package:habo/services/device_time_zone_provider.dart';
import 'package:habo/services/notification_gateway.dart';
import 'package:habo/services/notification_service.dart';

import '../mocks/fake_notification_gateway.dart';

final _now = DateTime(2027, 1, 4, 12);

Habit _habit({
  int id = 1,
  bool notification = true,
  Map<DateTime, List> events = const {},
}) {
  return Habit(
    habitData: HabitData(
      id: id,
      position: 0,
      title: 'Read',
      twoDayRule: false,
      cue: '',
      routine: '',
      reward: '',
      showReward: false,
      advanced: false,
      events: SplayTreeMap<DateTime, List>.from(events),
      notification: notification,
      notTime: const TimeOfDay(hour: 15, minute: 0),
      sanction: '',
      showSanction: false,
      accountant: '',
    ),
  );
}

const _planned = ScheduledReminder(
  id: 1,
  channelKey: habitChannelKey,
  title: 'Habo',
  body: 'Read',
  hour: 15,
  minute: 0,
  timeZone: 'Europe/Istanbul',
);

NotificationService _service(FakeNotificationGateway gateway) =>
    NotificationService(
      gateway: gateway,
      timeZoneProvider: DeviceTimeZoneProvider(
        reader: () async => gateway.zone,
      ),
      clock: () => _now,
    );

void main() {
  group('NotificationService rules', () {
    test('plans a missing reminder at the chosen time', () async {
      final gateway = FakeNotificationGateway();

      await _service(gateway).refreshHabitReminders([_habit()]);

      final reminder = gateway.planned[1]!;
      expect(reminder.hour, 15);
      expect(reminder.minute, 0);
      expect(reminder.body, 'Read');
      expect(reminder.date, isNull);
    });

    test('does not plan a reminder twice', () async {
      final gateway = FakeNotificationGateway(planned: const [_planned]);

      await _service(gateway).refreshHabitReminders([_habit()]);

      expect(gateway.scheduleCalls, isEmpty);
    });

    test('skips a habit whose reminder is turned off', () async {
      final gateway = FakeNotificationGateway();

      await _service(gateway)
          .refreshHabitReminders([_habit(notification: false)]);

      expect(gateway.planned, isEmpty);
    });

    test('skips a habit that is already completed today', () async {
      final gateway = FakeNotificationGateway();

      await _service(gateway).refreshHabitReminders([
        _habit(
          events: {
            DateTime(2027, 1, 4): [DayType.check, ''],
          },
        ),
      ]);

      expect(gateway.planned, isEmpty);
    });

    test('plans the reminder when the event of today is empty', () async {
      final gateway = FakeNotificationGateway();

      await _service(gateway).refreshHabitReminders([
        _habit(events: {DateTime(2027, 1, 4): []}),
      ]);

      expect(gateway.planned.keys, [1]);
    });

    test('moves the reminder to tomorrow after completing today', () async {
      final gateway = FakeNotificationGateway(planned: const [_planned]);

      _service(gateway).handleHabitEventAdded(1, _now, [DayType.check, '']);
      await pumpEventQueue();

      expect(gateway.planned[1]!.date, DateTime(2027, 1, 5));
      expect(gateway.planned[1]!.hour, 15);
    });

    test('makes the reminder daily again when the event is deleted', () async {
      final gateway = FakeNotificationGateway(
        planned: [
          _planned.replanned(
            timeZone: 'Europe/Istanbul',
            date: DateTime(2027, 1, 5),
          ),
        ],
      );

      _service(gateway).handleHabitEventDeleted(1, _now);
      await pumpEventQueue();

      expect(gateway.planned[1]!.date, isNull);
    });

    test('does nothing on a platform without notifications', () async {
      final gateway = FakeNotificationGateway(isSupported: false);
      final service = _service(gateway);

      await service.refreshHabitReminders([_habit()]);
      service.setHabitNotification(
        1,
        const TimeOfDay(hour: 9, minute: 0),
        'Habo',
        'Read',
      );
      await pumpEventQueue();

      expect(gateway.scheduleCalls, isEmpty);
    });
  });
}
