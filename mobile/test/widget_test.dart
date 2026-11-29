import 'package:alasr/l10n.dart';
import 'package:alasr/services/prayer.dart';
import 'package:alasr/services/qibla_info.dart';
import 'package:alasr/services/quran.dart';
import 'package:alasr/services/settings.dart';
import 'package:alasr/services/azan_sounds.dart';

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  const baku = SavedLocation(40.4093, 49.8671, 'Bakı');

  test('prayer times are in chronological order', () {
    const calc = PrayerCalculator(method: 'turkey', madhab: 'hanafi');
    final day = calc.forDay(baku, DateTime(2026, 3, 21));
    final times = prayerKeys.map((k) => day.times[k]!).toList();
    for (var i = 1; i < times.length; i++) {
      expect(times[i].isAfter(times[i - 1]), isTrue, reason: '${prayerKeys[i]} after ${prayerKeys[i - 1]}');
    }
  });

  test('hanafi Asr is later than shafi Asr', () {
    final d = DateTime(2026, 6, 1);
    final h = const PrayerCalculator(method: 'turkey', madhab: 'hanafi').forDay(baku, d).times['asr']!;
    final s = const PrayerCalculator(method: 'turkey', madhab: 'shafi').forDay(baku, d).times['asr']!;
    expect(h.isAfter(s), isTrue);
  });

  test('next prayer after Isha is tomorrow Fajr', () {
    const calc = PrayerCalculator(method: 'turkey', madhab: 'hanafi');
    final today = calc.forDay(baku, DateTime(2026, 5, 10));
    final after = today.times['isha']!.add(const Duration(minutes: 1));
    final next = calc.next(baku, after);
    expect(next.key, 'fajr');
    expect(next.value.isAfter(after), isTrue);
    expect(next.value.difference(after).inHours, lessThan(12));
  });

  test('Qibla from Baku points south-west', () {
    final q = PrayerCalculator.qiblaDirection(baku);
    expect(q, greaterThan(190));
    expect(q, lessThan(215));
  });

  test('basmala is stripped from ayah 1 except Al-Fatiha', () {
    const text = '${QuranRepository.bismillah} وَٱلْعَصْرِ';
    expect(QuranRepository.cleanArabic(103, 1, text), 'وَٱلْعَصْرِ');
    expect(QuranRepository.cleanArabic(1, 1, QuranRepository.bismillah), QuranRepository.bismillah);
    expect(QuranRepository.cleanArabic(103, 2, '﻿إِنَّ'), 'إِنَّ');
  });

  test('audio url format', () {
    const a = Ayah(103, 1, '', null, null);
    expect(a.audioUrl('Alafasy_128kbps'), 'https://everyayah.com/data/Alafasy_128kbps/103001.mp3');
  });

  test('every key exists in both languages', () {
    for (final key in ['fajr', 'reminder_body', 'qibla_hint', 'play_from_here']) {
      expect(const L10n('az').t(key), isNot(key));
      expect(const L10n('ru').t(key), isNot(key));
    }
  });

  test('azan sound follows single / individual mode', () async {
    SharedPreferences.setMockInitialValues({});
    final s = await Settings.load();
    expect(s.effectiveSound('asr'), defaultAzanSound);
    s.azanSound = 'vibrate';
    s.setAzanSoundFor('asr', 'silent');
    expect(s.effectiveSound('asr'), 'vibrate', reason: 'single mode uses the common sound');
    s.azanMode = 'individual';
    expect(s.effectiveSound('asr'), 'silent');
    expect(s.effectiveSound('fajr'), 'vibrate', reason: 'falls back to the common sound');
    s.setAzanOffset('isha', 99);
    expect(s.azanOffset('isha'), 30, reason: 'offset is clamped');
    expect(azanSoundById('unknown').id, defaultAzanSound);
  });

  test('saved location keeps country and update time', () {
    final loc = SavedLocation(
      40.4,
      49.8,
      'Bakı',
      country: 'Azərbaycan',
      countryCode: 'AZ',
      updatedAt: DateTime(2026, 1, 1),
    );
    final back = SavedLocation.fromJson(loc.toJson());
    expect(back.countryCode, 'AZ');
    expect(back.updatedAt, DateTime(2026, 1, 1));
    expect(back.coordinates, '40.40000, 49.80000');
  });

  test('magnetic declination matches WMM-2025 reference values', () {
    final at = DateTime(2026, 11, 29);
    expect(magneticDeclination(40.4093, 49.8671, at: at), closeTo(6.523, 0.05)); // Baku
    expect(magneticDeclination(55.7558, 37.6173, at: at), closeTo(12.156, 0.05)); // Moscow
  });

  test('distance to the Kaaba', () {
    expect(distanceToKaabaKm(kaabaLat, kaabaLng), closeTo(0, 0.001));
    expect(distanceToKaabaKm(40.4093, 49.8671), closeTo(2300, 60)); // Baku ~2.3k km
  });

  test('every bundled azan has its files and labels', () {
    for (final a in bundledAzans) {
      expect(File('android/app/src/main/res/raw/${a.androidRaw}.mp3').existsSync(), isTrue, reason: a.id);
      expect(File('assets/azan/${a.iosFile}').existsSync(), isTrue, reason: a.id);
      expect(File(a.previewAsset!).existsSync(), isTrue, reason: a.id);
      for (final lang in L10n.supported) {
        expect(L10n(lang).t('sound_${a.id}'), isNot('sound_${a.id}'));
      }
    }
  });
}
