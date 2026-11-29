import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import 'azan_sounds.dart';
import 'prayer.dart';
import 'settings.dart';

/// Schedules local azan notifications (and optional pre-reminders) for the
/// coming days. They are re-scheduled every time the app starts or a setting
/// changes, so the window keeps moving forward. iOS allows max. 64 pending
/// notifications, so the window is shortened when pre-reminders are on.
class PrayerNotifications {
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

  /// Android notification channels are fixed per sound, so each sound gets its own channel.
  static NotificationDetails azanDetails(AzanSound sound) {
    final isSilent = sound == AzanSound.silent;
    final isVibrate = sound == AzanSound.vibrate;
    return NotificationDetails(
      android: AndroidNotificationDetails(
        'azan_${sound.id}',
        'Azan: ${sound.name ?? sound.id}',
        channelDescription: 'Prayer time azan',
        importance: isSilent ? Importance.defaultImportance : Importance.high,
        priority: Priority.high,
        category: AndroidNotificationCategory.alarm,
        playSound: !isSilent && !isVibrate,
        sound: sound.isBundled ? RawResourceAndroidNotificationSound(sound.androidRaw) : null,
        enableVibration: !isSilent,
        vibrationPattern: isVibrate ? Int64List.fromList([0, 600, 300, 600, 300, 600]) : null,
      ),
      iOS: DarwinNotificationDetails(presentAlert: true, presentSound: !isSilent && !isVibrate, sound: sound.iosFile),
    );
  }

  static const _reminderDetails = NotificationDetails(
    android: AndroidNotificationDetails(
      'prayer_reminder',
      'Prayer reminder',
      channelDescription: 'Reminder before the prayer time',
      importance: Importance.high,
      priority: Priority.high,
      category: AndroidNotificationCategory.reminder,
    ),
    iOS: DarwinNotificationDetails(presentAlert: true, presentSound: true),
  );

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

    final pre = s.preReminder;
    final daysAhead = pre > 0 ? 6 : 12; // 6 days * 5 prayers * 2 = 60 <= 64 (iOS limit)
    final now = DateTime.now();

    Future<void> schedule(int id, DateTime at, String title, String body, NotificationDetails details) async {
      if (!at.isAfter(now)) return;
      try {
        await _plugin.zonedSchedule(
          id: id,
          title: title,
          body: body,
          scheduledDate: tz.TZDateTime.from(at, tz.local),
          notificationDetails: details,
          androidScheduleMode: mode,
        );
      } catch (e) {
        debugPrint('schedule $id: $e');
      }
    }

    for (var d = 0; d < daysAhead; d++) {
      final day = calc.forDay(loc, now.add(Duration(days: d)));
      for (var i = 0; i < reminderPrayers.length; i++) {
        final key = reminderPrayers[i];
        if (!s.reminderFor(key)) continue;
        final time = day.times[key]!;
        final name = s.t(key);
        await schedule(
          d * 10 + i,
          time.add(Duration(minutes: s.azanOffset(key))),
          '$name — ${s.t('reminder_title')}',
          s.t('reminder_body').replaceAll('{prayer}', name),
          azanDetails(azanSoundById(s.effectiveSound(key))),
        );
        if (pre > 0) {
          await schedule(
            500 + d * 10 + i,
            time.subtract(Duration(minutes: pre)),
            name,
            s.t('reminder_body_before').replaceAll('{prayer}', name).replaceAll('{min}', '$pre'),
            _reminderDetails,
          );
        }
      }
    }
  }
}
