import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:habo/services/app_reminder_service.dart';
import 'package:habo/services/device_time_zone_provider.dart';
import 'package:habo/services/notification_gateway.dart';

import '../mocks/fake_notification_gateway.dart';

const _istanbul = 'Europe/Istanbul';
const _newYork = 'America/New_York';
const _eightPm = TimeOfDay(hour: 20, minute: 0);

const _planned = ScheduledReminder(
  id: AppReminderService.reminderId,
  channelKey: appChannelKey,
  title: 'Habo',
  body: 'Check your habits',
  hour: 20,
  minute: 0,
  timeZone: _istanbul,
);

String _body() => 'Check your habits';

AppReminderService _service(
  FakeNotificationGateway gateway, {
  required TimeZoneReader zone,
}) {
  return AppReminderService(
    gateway: gateway,
    timeZoneProvider: DeviceTimeZoneProvider(reader: zone),
  );
}

void main() {
  group('AppReminderService', () {
    test('KK-4: reminder moves to the new zone at the same hour', () async {
      final gateway = FakeNotificationGateway(planned: const [_planned]);

      await _service(
        gateway,
        zone: () async => _newYork,
      ).refresh(_eightPm, body: _body);

      final reminder = gateway.planned[AppReminderService.reminderId]!;
      expect(reminder.timeZone, _newYork);
      expect(reminder.hour, 20);
      expect(reminder.channelKey, appChannelKey);
    });

    test('KK-4: nothing is planned again in the same zone', () async {
      final gateway = FakeNotificationGateway(planned: const [_planned]);

      await _service(
        gateway,
        zone: () async => _istanbul,
      ).refresh(_eightPm, body: _body);

      expect(gateway.scheduleCalls, isEmpty);
    });

    test('plans the reminder when it is missing', () async {
      final gateway = FakeNotificationGateway();

      await _service(
        gateway,
        zone: () async => _istanbul,
      ).refresh(_eightPm, body: _body);

      expect(gateway.scheduleCalls, [AppReminderService.reminderId]);
    });

    test('KK-7: the reminder is kept when the zone cannot be read', () async {
      final gateway = FakeNotificationGateway(planned: const [_planned]);

      await _service(
        gateway,
        zone: () async => throw PlatformException(code: 'unavailable'),
      ).refresh(_eightPm, body: _body);

      expect(
        gateway.planned[AppReminderService.reminderId]!.timeZone,
        _istanbul,
      );
      expect(gateway.scheduleCalls, isEmpty);
    });

    test('an error while planning does not reach the caller', () async {
      final gateway = FakeNotificationGateway();

      await expectLater(
        _service(gateway, zone: () async => _istanbul).refresh(
          _eightPm,
          body: () => throw StateError('translations are not loaded'),
        ),
        completes,
      );
      expect(gateway.planned, isEmpty);
    });

    test('cancel removes only the daily reminder', () async {
      final gateway = FakeNotificationGateway(
        planned: const [
          _planned,
          ScheduledReminder(
            id: 1,
            channelKey: habitChannelKey,
            title: 'Habo',
            body: 'Read',
            hour: 15,
            minute: 0,
            timeZone: _istanbul,
          ),
        ],
      );

      await _service(gateway, zone: () async => _istanbul).cancel();

      expect(gateway.planned.keys, [1]);
    });
  });
}
