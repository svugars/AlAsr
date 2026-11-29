import 'package:flutter/foundation.dart';

import 'services/api.dart';
import 'services/audio.dart';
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

  Future<void> rescheduleReminders() async {
    try {
      await notifications.reschedule(settings, calculator);
    } catch (e) {
      debugPrint('reminders: $e');
    }
  }
}
