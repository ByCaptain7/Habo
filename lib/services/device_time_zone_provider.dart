import 'package:flutter/foundation.dart';
import 'package:flutter_timezone/flutter_timezone.dart';

/// Reads the raw time zone identifier from the platform.
typedef TimeZoneReader = Future<String> Function();

/// Provides the time zone the device is using right now.
///
/// awesome_notifications reads the time zone once and keeps it for the lifetime
/// of the process on Android, so it still returns the old value when the user
/// travels while Habo stays in the background. This class asks the platform
/// again on every call.
class DeviceTimeZoneProvider {
  DeviceTimeZoneProvider({TimeZoneReader? reader})
    : _reader = reader ?? _readFromPlatform;

  final TimeZoneReader _reader;

  static Future<String> _readFromPlatform() async {
    final info = await FlutterTimezone.getLocalTimezone();
    return info.identifier;
  }

  /// Returns an identifier such as `Europe/Istanbul`, or null when the platform
  /// cannot tell. Reminders must keep working without it, so this never throws.
  Future<String?> currentTimeZone() async {
    try {
      final identifier = (await _reader()).trim();
      return identifier.isEmpty ? null : identifier;
    } catch (e) {
      debugPrint('Could not read the device time zone: $e');
      return null;
    }
  }
}

/// Whether a reminder planned in [scheduled] has to be planned again because the
/// device is now in [current].
///
/// An unknown [current] zone never counts as a change: keeping the existing
/// reminder is safer than replacing it based on a guess.
bool hasTimeZoneChanged({
  required String? scheduled,
  required String? current,
}) {
  return current != null && scheduled != current;
}
