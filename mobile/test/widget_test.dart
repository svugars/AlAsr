import 'package:alasr/l10n.dart';
import 'package:alasr/services/prayer.dart';
import 'package:alasr/services/quran.dart';
import 'package:alasr/services/settings.dart';
import 'package:flutter_test/flutter_test.dart';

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
}
