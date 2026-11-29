import 'package:flutter/foundation.dart';

import 'services/api.dart';
import 'services/audio.dart';
import 'services/location.dart';
import 'services/notifications.dart';
import 'services/prayer.dart';
import 'services/quran.dart';
import 'services/settings.dart';

/// Wires the services together and reacts to settings changes.
class AppServices {
  final Settings settings;
  final Api api;
  final QuranRepository quran;
  final AyahPlayer player;
  final PrayerNotifications notifications;

  AppServices._(this.settings, this.api, this.quran, this.player, this.notifications);

  static Future<AppServices> create() async {
    final settings = await Settings.load();
    final api = Api(settings);
    final s = AppServices._(settings, api, QuranRepository(), AyahPlayer(), PrayerNotifications());
    await api.init();
    s.player.onAyahStart = (a, reciter) => api.track('ayah_play', surah: a.surah, ayah: a.number, value: reciter);
    api.addListener(s._onConfig);
    return s;
  }

  PrayerCalculator get calculator => PrayerCalculator(
    method: settings.calcMethod ?? api.config.defaultCalculationMethod,
    madhab: settings.madhab ?? api.config.defaultMadhab,
  );

  String get reciter {
    final id = settings.reciter;
    final list = api.config.reciters;
    if (id != null && list.any((r) => r.id == id)) return id;
    return api.config.defaultReciter;
  }

  void _onConfig() {
    // Editions may have been changed from the admin panel.
    if (quran.state == QuranState.ready) quran.load(api.config);
  }

  /// True while a location request is running (drives the refresh spinner).
  final locating = ValueNotifier<bool>(false);
  LocateError? lastLocateError;

  /// Detects the location automatically (page 002). Returns the error, if any.
  Future<LocateError?> refreshLocation() async {
    if (locating.value) return null;
    locating.value = true;
    try {
      final r = await LocationService.current();
      lastLocateError = r.error;
      if (r.location != null) {
        settings.location = r.location;
        await notifications.requestPermission();
        await rescheduleReminders();
      }
      return r.error;
    } finally {
      locating.value = false;
    }
  }

  /// Refreshes the location when there is none yet or it is older than [LocationService.maxAge].
  Future<void> autoRefreshLocation() async {
    final loc = settings.location;
    final stale = loc?.updatedAt == null || DateTime.now().difference(loc!.updatedAt!) > LocationService.maxAge;
    if (loc == null || stale) await refreshLocation();
  }

  Future<void> rescheduleReminders() async {
    try {
      await notifications.reschedule(settings, calculator);
    } catch (e) {
      debugPrint('reminders: $e');
    }
  }
}
