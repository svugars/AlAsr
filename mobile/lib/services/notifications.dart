import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import 'azan_sounds.dart';
import 'prayer.dart';
import 'settings.dart';
import 'sound_service.dart';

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

  /// Android 12+: whether azans can fire at the exact minute (otherwise Android may delay them).
  Future<bool> canScheduleExact() async {
    if (kIsWeb || !Platform.isAndroid) return true;
    await init();
    final a = _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
    return await a?.canScheduleExactNotifications() ?? true;
  }

  /// Opens the system screen where the user allows exact alarms.
  Future<void> requestExact() async {
    final a = _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
    await a?.requestExactAlarmsPermission();
  }

  /// Android notification channels are fixed per sound, so each sound gets its own
  /// channel. The custom file gets a new channel each time it is replaced.
  static NotificationDetails azanDetails(AzanSound sound, {Settings? settings, String? customUri}) {
    final isSilent = sound == AzanSound.silent;
    final isVibrate = sound == AzanSound.vibrate;
    final isCustom = sound == AzanSound.custom;
    AndroidNotificationSound? androidSound;
    String? iosSound = sound.iosFile;
    var channelId = 'azan_${sound.id}';
    if (sound.isBundled) androidSound = RawResourceAndroidNotificationSound(sound.androidRaw);
    if (isCustom) {
      channelId = 'azan_custom_${settings?.customSoundVersion ?? 0}';
      if (customUri != null) androidSound = UriAndroidNotificationSound(customUri);
      iosSound = settings?.customIosFile;
    }
    return NotificationDetails(
      android: AndroidNotificationDetails(
        channelId,
        isCustom ? 'Azan: ${settings?.customSoundName ?? 'custom'}' : 'Azan: ${sound.id}',
        channelDescription: 'Prayer time azan',
        importance: isSilent ? Importance.defaultImportance : Importance.high,
        priority: Priority.high,
        category: AndroidNotificationCategory.alarm,
        playSound: !isSilent && !isVibrate,
        sound: androidSound,
        enableVibration: !isSilent,
        vibrationPattern: isVibrate ? Int64List.fromList([0, 600, 300, 600, 300, 600]) : null,
      ),
      iOS: DarwinNotificationDetails(presentAlert: true, presentSound: !isSilent && !isVibrate, sound: iosSound),
    );
  }

  /// Removes channels of custom files that were replaced (Android).
  Future<void> _cleanupCustomChannels(Settings s) async {
    if (!Platform.isAndroid) return;
    final a = _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
    for (var v = 0; v < s.customSoundVersion; v++) {
      try {
        await a?.deleteNotificationChannel(channelId: 'azan_custom_$v');
      } catch (_) {}
    }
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

    await _cleanupCustomChannels(s);
    // Re-grant the system UI access to the custom file (grants do not survive reboots).
    String? customUri;
    if (Platform.isAndroid &&
        s.customSoundPath != null &&
        reminderPrayers.any((p) => s.effectiveSound(p) == 'custom')) {
      customUri = await SoundService.androidUri(s.customSoundPath!);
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
          azanDetails(azanSoundById(s.effectiveSound(key)), settings: s, customUri: customUri),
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
