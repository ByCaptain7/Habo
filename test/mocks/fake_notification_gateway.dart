import 'package:habo/services/notification_gateway.dart';

/// In-memory [NotificationGateway] that remembers what was planned.
class FakeNotificationGateway implements NotificationGateway {
  FakeNotificationGateway({
    this.isSupported = true,
    this.allowed = true,
    this.zone = 'Europe/Istanbul',
    List<ScheduledReminder> planned = const [],
  }) : planned = {for (final reminder in planned) reminder.id: reminder};

  @override
  final bool isSupported;

  bool allowed;

  /// The zone the notification library believes the device is in.
  String zone;

  /// Reminders currently planned, by id.
  final Map<int, ScheduledReminder> planned;

  /// Ids passed to [schedule], in order.
  final List<int> scheduleCalls = [];

  @override
  Future<bool> isAllowed() async => allowed;

  @override
  Future<String> libraryTimeZone() async => zone;

  @override
  Future<List<ScheduledReminder>> listScheduled() async =>
      planned.values.toList();

  @override
  Future<void> schedule(ScheduledReminder reminder) async {
    scheduleCalls.add(reminder.id);
    planned[reminder.id] = reminder;
  }

  @override
  Future<void> cancel(int id) async => planned.remove(id);
}
