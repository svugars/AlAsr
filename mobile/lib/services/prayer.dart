import 'package:adhan/adhan.dart';

import 'settings.dart';

/// Prayers shown in the app, in order. `sunrise` is shown but never reminded.
const prayerKeys = ['fajr', 'sunrise', 'dhuhr', 'asr', 'maghrib', 'isha'];
const reminderPrayers = ['fajr', 'dhuhr', 'asr', 'maghrib', 'isha'];

const calcMethodNames = <String, String>{
  'turkey': 'Diyanet (Türkiyə)',
  'muslim_world_league': 'Muslim World League',
  'egyptian': 'Egyptian General Authority',
  'karachi': 'Karachi',
  'umm_al_qura': 'Umm al-Qura',
  'dubai': 'Dubai',
  'qatar': 'Qatar',
  'kuwait': 'Kuwait',
  'moon_sighting_committee': 'Moonsighting Committee',
  'singapore': 'Singapore',
  'north_america': 'ISNA (North America)',
  'tehran': 'Tehran',
};

class DayTimes {
  final DateTime date;
  final Map<String, DateTime> times;
  const DayTimes(this.date, this.times);
}

class PrayerCalculator {
  final String method;
  final String madhab;
  const PrayerCalculator({required this.method, required this.madhab});

  CalculationParameters _params() {
    final m = CalculationMethod.values.firstWhere((e) => e.name == method, orElse: () => CalculationMethod.turkey);
    final p = m.getParameters();
    p.madhab = madhab == 'shafi' ? Madhab.shafi : Madhab.hanafi;
    // Keeps times sane in the far north/south (e.g. summer nights in Russia).
    p.highLatitudeRule = HighLatitudeRule.twilight_angle;
    return p;
  }

  DayTimes forDay(SavedLocation loc, DateTime day) {
    final pt = PrayerTimes(Coordinates(loc.lat, loc.lng), DateComponents(day.year, day.month, day.day), _params());
    return DayTimes(DateTime(day.year, day.month, day.day), {
      'fajr': pt.fajr.toLocal(),
      'sunrise': pt.sunrise.toLocal(),
      'dhuhr': pt.dhuhr.toLocal(),
      'asr': pt.asr.toLocal(),
      'maghrib': pt.maghrib.toLocal(),
      'isha': pt.isha.toLocal(),
    });
  }

  /// Next prayer (excluding sunrise) after [now]; looks into tomorrow after Isha.
  MapEntry<String, DateTime> next(SavedLocation loc, DateTime now) {
    for (var d = 0; d < 2; d++) {
      final day = forDay(loc, now.add(Duration(days: d)));
      for (final k in reminderPrayers) {
        final t = day.times[k]!;
        if (t.isAfter(now)) return MapEntry(k, t);
      }
    }
    return MapEntry('fajr', forDay(loc, now.add(const Duration(days: 1))).times['fajr']!);
  }

  static double qiblaDirection(SavedLocation loc) => Qibla(Coordinates(loc.lat, loc.lng)).direction;
}
