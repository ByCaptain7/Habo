import 'dart:io';

import 'package:awesome_notifications/awesome_notifications.dart';
import 'package:habo/constants.dart';

bool platformSupportsNotifications() => Platform.isAndroid || Platform.isIOS;

void initializeNotifications() {
  AwesomeNotifications().initialize('resource://raw/res_app_icon', [
    NotificationChannel(
      channelKey: 'app_notifications_habo',
      channelName: 'App notifications',
      channelDescription: 'Notification channel for application notifications',
      defaultColor: HaboColors.primary,
      importance: NotificationImportance.Max,
      criticalAlerts: true,
    ),
    NotificationChannel(
      channelKey: 'habit_notifications_habo',
      channelName: 'Habit notifications',
      channelDescription: 'Notification channel for habit notifications',
      defaultColor: HaboColors.primary,
      importance: NotificationImportance.Max,
      criticalAlerts: true,
    ),
  ]);
}
