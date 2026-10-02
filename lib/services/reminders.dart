import 'dart:io';

import 'package:flutter/widgets.dart' show Color, ValueNotifier;
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../data/models.dart';

/// Daily expense reminder, scheduled with the OS so it fires while the app is closed.
class Reminders {
  final _plugin = FlutterLocalNotificationsPlugin();

  /// Set when the user taps a reminder; the shell opens Add Expense.
  final openAddExpense = ValueNotifier(false);

  static const _payload = 'add-expense';

  Future<void> init() async {
    tzdata.initializeTimeZones();
    try {
      final info = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(info.identifier));
    } catch (_) {
      // Unknown zone id: tz.local stays UTC and reminders drift by the offset.
      // ponytail: acceptable fallback; the zone database covers real devices.
    }
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('ic_stat_lifesync'),
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        ),
      ),
      onDidReceiveNotificationResponse: (r) {
        if (r.payload == _payload) openAddExpense.value = true;
      },
    );
    final launch = await _plugin.getNotificationAppLaunchDetails();
    if (launch?.didNotificationLaunchApp == true &&
        launch?.notificationResponse?.payload == _payload) {
      openAddExpense.value = true;
    }
  }

  /// Asked only when the user turns reminders on, never at startup.
  Future<bool> requestPermission() async {
    if (Platform.isAndroid) {
      return await _plugin
              .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
              ?.requestNotificationsPermission() ??
          false;
    }
    return await _plugin
            .resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>()
            ?.requestPermissions(alert: true, sound: true) ??
        false;
  }

  /// One weekly notification per selected weekday (ids 1–7).
  Future<void> schedule(Settings s) async {
    for (var day = 1; day <= 7; day++) {
      await _plugin.cancel(id: day);
    }
    if (!s.reminderEnabled) return;
    const details = NotificationDetails(
      android: AndroidNotificationDetails(
        'daily_reminder',
        'Daily expense reminder',
        channelDescription: 'A daily nudge to record your expenses',
        color: Color(0xFFC5E063),
      ),
      iOS: DarwinNotificationDetails(),
    );
    for (final day in s.reminderDays) {
      await _plugin.zonedSchedule(
        id: day,
        scheduledDate: _next(day, s.reminderHour, s.reminderMinute),
        notificationDetails: details,
        // ponytail: inexact avoids the exact-alarm permission; Android may
        // deliver a few minutes late in doze. Switch to exactAllowWhileIdle
        // plus SCHEDULE_EXACT_ALARM if users need the minute.
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        title: 'LifeSync',
        body: s.reminderMessage,
        payload: _payload,
        matchDateTimeComponents: DateTimeComponents.dayOfWeekAndTime,
      );
    }
  }

  tz.TZDateTime _next(int weekday, int hour, int minute) {
    final now = tz.TZDateTime.now(tz.local);
    var t = tz.TZDateTime(tz.local, now.year, now.month, now.day, hour, minute);
    while (t.weekday != weekday || !t.isAfter(now)) {
      t = tz.TZDateTime(tz.local, t.year, t.month, t.day + 1, hour, minute);
    }
    return t;
  }
}
