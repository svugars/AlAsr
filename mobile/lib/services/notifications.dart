import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import 'prayer.dart';
import 'settings.dart';

/// Schedules local prayer-time reminders for the next [daysAhead] days.
/// They are re-scheduled every time the app starts or settings change, so the
/// window keeps moving forward (iOS allows max. 64 pending notifications).
class PrayerNotifications {
  static const daysAhead = 7;
  final _plugin = FlutterLocalNotificationsPlugin();
  bool _initialized = false;

  Future<void> init() async {
    if (_initialized) return;
    tzdata.initializeTimeZones();
    try {
      final name = (await FlutterTimezone.getLocalTimezone()).identifier;
      tz.setLocalLocation(tz.getLocation(name));
    } catch (e) {
      debugPrint('timezone: $e');
    }
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        ),
      ),
    );
    _initialized = true;
  }

  /// Asks for notification permission. Returns false if the user refused.
  Future<bool> requestPermission() async {
    await init();
    if (Platform.isAndroid) {
      final a = _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
      return await a?.requestNotificationsPermission() ?? true;
    }
    if (Platform.isIOS) {
      final i = _plugin.resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>();
      return await i?.requestPermissions(alert: true, sound: true, badge: false) ?? false;
    }
    return false;
  }

  Future<void> reschedule(Settings s, PrayerCalculator calc) async {
    await init();
    await _plugin.cancelAll();
    final loc = s.location;
    if (!s.remindersEnabled || loc == null) return;

    var mode = AndroidScheduleMode.inexactAllowWhileIdle;
    if (Platform.isAndroid) {
      final a = _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
      if (await a?.canScheduleExactNotifications() ?? false) mode = AndroidScheduleMode.exactAllowWhileIdle;
    }

    const details = NotificationDetails(
      android: AndroidNotificationDetails(
        'prayer_times',
        'Prayer times',
        channelDescription: 'Prayer time reminders',
        importance: Importance.high,
        priority: Priority.high,
        category: AndroidNotificationCategory.reminder,
      ),
      iOS: DarwinNotificationDetails(presentAlert: true, presentSound: true),
    );

    final now = DateTime.now();
    final offset = s.reminderOffset;
    for (var d = 0; d < daysAhead; d++) {
      final day = calc.forDay(loc, now.add(Duration(days: d)));
      for (var i = 0; i < reminderPrayers.length; i++) {
        final key = reminderPrayers[i];
        if (!s.reminderFor(key)) continue;
        final at = day.times[key]!.subtract(Duration(minutes: offset));
        if (!at.isAfter(now)) continue;
        final prayerName = s.t(key);
        final body = offset == 0
            ? s.t('reminder_body').replaceAll('{prayer}', prayerName)
            : s.t('reminder_body_before').replaceAll('{prayer}', prayerName).replaceAll('{min}', '$offset');
        try {
          await _plugin.zonedSchedule(
            id: d * 10 + i,
            title: '$prayerName — ${s.t('reminder_title')}',
            body: body,
            scheduledDate: tz.TZDateTime.from(at, tz.local),
            notificationDetails: details,
            androidScheduleMode: mode,
          );
        } catch (e) {
          debugPrint('schedule $key: $e');
        }
      }
    }
  }
}
