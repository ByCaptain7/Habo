import 'dart:collection';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:habo/constants.dart';
import 'package:habo/habits/habit.dart';
import 'package:habo/model/habit_data.dart';
import 'package:habo/services/device_time_zone_provider.dart';
import 'package:habo/services/notification_gateway.dart';
import 'package:habo/services/notification_service.dart';

import '../mocks/fake_notification_gateway.dart';

const _istanbul = 'Europe/Istanbul';
const _newYork = 'America/New_York';
final _now = DateTime(2027, 1, 4, 12);

Habit _habit({
  int id = 1,
  bool notification = true,
  bool archived = false,
  bool completedToday = false,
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
      events: SplayTreeMap<DateTime, List>.from({
        if (completedToday) DateTime(2027, 1, 4): [DayType.check, ''],
      }),
      notification: notification,
      notTime: const TimeOfDay(hour: 15, minute: 0),
      sanction: '',
      showSanction: false,
      accountant: '',
      archived: archived,
    ),
  );
}

ScheduledReminder _reminder({int id = 1, DateTime? date}) => ScheduledReminder(
  id: id,
  channelKey: habitChannelKey,
  title: 'Habo',
  body: 'Read',
  hour: 15,
  minute: 0,
  timeZone: _istanbul,
  date: date,
);

/// Fails for one habit, like a platform error while planning would.
class _FailingGateway extends FakeNotificationGateway {
  _FailingGateway({required this.failingId, super.planned});

  final int failingId;

  @override
  Future<void> schedule(ScheduledReminder reminder) async {
    if (reminder.id == failingId) throw PlatformException(code: 'failed');
    await super.schedule(reminder);
  }
}

NotificationService _service(
  FakeNotificationGateway gateway, {
  required TimeZoneReader zone,
}) {
  return NotificationService(
    gateway: gateway,
    timeZoneProvider: DeviceTimeZoneProvider(reader: zone),
    clock: () => _now,
  );
}

void main() {
  group('Habit reminders after a time zone change', () {
    test('KK-1: reminder moves to the new zone at the same hour', () async {
      final gateway = FakeNotificationGateway(planned: [_reminder()]);

      await _service(
        gateway,
        zone: () async => _newYork,
      ).refreshHabitReminders([_habit()]);

      final reminder = gateway.planned[1]!;
      expect(reminder.timeZone, _newYork);
      expect(reminder.hour, 15);
      expect(reminder.minute, 0);
      expect(reminder.date, isNull);
    });

    test('KK-1: every habit is updated, not only the first one', () async {
      final gateway = FakeNotificationGateway(
        planned: [_reminder(id: 1), _reminder(id: 2)],
      );

      await _service(
        gateway,
        zone: () async => _newYork,
      ).refreshHabitReminders([_habit(id: 1), _habit(id: 2)]);

      expect(gateway.planned.values.map((r) => r.timeZone), [
        _newYork,
        _newYork,
      ]);
    });

    test('KK-2: works while the library still reports the old zone', () async {
      final gateway = FakeNotificationGateway(
        zone: _istanbul,
        planned: [_reminder()],
      );

      await _service(
        gateway,
        zone: () async => _newYork,
      ).refreshHabitReminders([_habit()]);

      expect(gateway.planned[1]!.timeZone, _newYork);
    });

    test('KK-3: nothing is planned again in the same zone', () async {
      final gateway = FakeNotificationGateway(planned: [_reminder()]);

      await _service(
        gateway,
        zone: () async => _istanbul,
      ).refreshHabitReminders([_habit()]);

      expect(gateway.scheduleCalls, isEmpty);
    });

    test('KK-3: a second refresh after the change plans nothing', () async {
      final gateway = FakeNotificationGateway(planned: [_reminder()]);
      final service = _service(gateway, zone: () async => _newYork);

      await service.refreshHabitReminders([_habit()]);
      await service.refreshHabitReminders([_habit()]);

      expect(gateway.scheduleCalls, [1]);
    });

    test('KK-5: a completed habit reminds again only tomorrow', () async {
      final gateway = FakeNotificationGateway(
        planned: [_reminder(date: DateTime(2027, 1, 5))],
      );

      await _service(
        gateway,
        zone: () async => _newYork,
      ).refreshHabitReminders([_habit(completedToday: true)]);

      expect(gateway.planned[1]!.timeZone, _newYork);
      expect(gateway.planned[1]!.date, DateTime(2027, 1, 5));
    });

    test('KK-6: archived and silent habits get no reminder', () async {
      final gateway = FakeNotificationGateway();

      await _service(gateway, zone: () async => _newYork).refreshHabitReminders(
        [_habit(id: 1, archived: true), _habit(id: 2, notification: false)],
      );

      expect(gateway.planned, isEmpty);
    });

    test('KK-7: reminders are kept when the zone cannot be read', () async {
      final gateway = FakeNotificationGateway(planned: [_reminder()]);

      await _service(
        gateway,
        zone: () async => throw PlatformException(code: 'unavailable'),
      ).refreshHabitReminders([_habit()]);

      expect(gateway.planned[1]!.timeZone, _istanbul);
      expect(gateway.scheduleCalls, isEmpty);
    });

    test('KK-7: a new reminder falls back to the library zone', () async {
      final gateway = FakeNotificationGateway(zone: _istanbul);

      await _service(
        gateway,
        zone: () async => throw PlatformException(code: 'unavailable'),
      ).refreshHabitReminders([_habit()]);

      expect(gateway.planned[1]!.timeZone, _istanbul);
    });

    test('a failing reminder does not stop the remaining ones', () async {
      final gateway = _FailingGateway(
        failingId: 2,
        planned: [_reminder(id: 1), _reminder(id: 2), _reminder(id: 3)],
      );

      await _service(
        gateway,
        zone: () async => _newYork,
      ).refreshHabitReminders([_habit(id: 1), _habit(id: 2), _habit(id: 3)]);

      expect(gateway.planned[1]!.timeZone, _newYork);
      expect(gateway.planned[2]!.timeZone, _istanbul);
      expect(gateway.planned[3]!.timeZone, _newYork);
    });
  });
}
