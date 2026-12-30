import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:habo/services/device_time_zone_provider.dart';

void main() {
  group('DeviceTimeZoneProvider', () {
    test('returns the identifier reported by the device', () async {
      final provider = DeviceTimeZoneProvider(
        reader: () async => 'Europe/Istanbul',
      );

      expect(await provider.currentTimeZone(), 'Europe/Istanbul');
    });

    test('reads the zone again on every call', () async {
      var deviceZone = 'Europe/Istanbul';
      final provider = DeviceTimeZoneProvider(reader: () async => deviceZone);
      expect(await provider.currentTimeZone(), 'Europe/Istanbul');

      deviceZone = 'America/New_York';

      expect(await provider.currentTimeZone(), 'America/New_York');
    });

    test('returns null instead of throwing when the platform fails', () async {
      final provider = DeviceTimeZoneProvider(
        reader: () async => throw PlatformException(code: 'unavailable'),
      );

      expect(await provider.currentTimeZone(), isNull);
    });

    test('treats a blank identifier as unknown', () async {
      final provider = DeviceTimeZoneProvider(reader: () async => '  ');

      expect(await provider.currentTimeZone(), isNull);
    });
  });

  group('hasTimeZoneChanged', () {
    test('is false when both zones are the same', () {
      expect(
        hasTimeZoneChanged(
          scheduled: 'Europe/Istanbul',
          current: 'Europe/Istanbul',
        ),
        isFalse,
      );
    });

    test('is true when the device moved to another zone', () {
      expect(
        hasTimeZoneChanged(
          scheduled: 'Europe/Istanbul',
          current: 'America/New_York',
        ),
        isTrue,
      );
    });

    test('is false when the current zone is unknown', () {
      expect(
        hasTimeZoneChanged(scheduled: 'Europe/Istanbul', current: null),
        isFalse,
      );
    });
  });
}
