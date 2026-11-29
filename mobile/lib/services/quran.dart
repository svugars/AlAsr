import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

import '../config.dart';

class Surah {
  final int number;
  final String arabicName;
  final String name; // transliteration, e.g. "Al-Asr"
  final String meaning; // English meaning from the API
  final bool meccan;
  final int ayahCount;
  const Surah(this.number, this.arabicName, this.name, this.meaning, this.meccan, this.ayahCount);
}

class Ayah {
  final int surah;
  final int number; // number in surah
  final String arabic;
  final String? az;
  final String? ru;
  const Ayah(this.surah, this.number, this.arabic, this.az, this.ru);

  /// Per-ayah audio on everyayah.com, e.g. .../Alafasy_128kbps/103001.mp3
  String audioUrl(String reciter) =>
      '${AppConfig.audioBase}/$reciter/${surah.toString().padLeft(3, '0')}${number.toString().padLeft(3, '0')}.mp3';
}

enum QuranState { idle, loading, ready, error }

/// Downloads the full Quran (Arabic + Azerbaijani + Russian) once from
/// api.alquran.cloud and keeps it on the device, so reading works offline.
class QuranRepository extends ChangeNotifier {
  final http.Client _http;
  QuranRepository({http.Client? client}) : _http = client ?? http.Client();

  static const bismillah = 'بِسْمِ ٱللَّهِ ٱلرَّحْمَٰنِ ٱلرَّحِيمِ';

  QuranState state = QuranState.idle;
  double progress = 0;
  String? error;

  List<Surah> surahs = const [];
  // [surah-1][ayah-1]
  List<List<Ayah>> _ayahs = const [];

  String _editionsKey = '';

  List<Ayah> ayahsOf(int surah) => surah >= 1 && surah <= _ayahs.length ? _ayahs[surah - 1] : const [];

  Future<Directory> _dir() async {
    final d = Directory('${(await getApplicationSupportDirectory()).path}/quran');
    if (!d.existsSync()) d.createSync(recursive: true);
    return d;
  }

  /// Loads the configured editions (from disk, downloading what is missing).
  Future<void> load(RemoteConfig cfg) async {
    final key = '${cfg.arabicEdition}|${cfg.azEdition}|${cfg.ruEdition}';
    if (state == QuranState.loading || (state == QuranState.ready && key == _editionsKey)) return;
    state = QuranState.loading;
    progress = 0;
    error = null;
    notifyListeners();
    try {
      final editions = [cfg.arabicEdition, cfg.azEdition, cfg.ruEdition];
      final data = <Map<String, dynamic>>[];
      for (var i = 0; i < editions.length; i++) {
        data.add(await _edition(editions[i]));
        progress = (i + 1) / editions.length;
        notifyListeners();
      }
      _build(data[0], data[1], data[2]);
      _editionsKey = key;
      state = QuranState.ready;
    } catch (e) {
      debugPrint('quran load: $e');
      error = '$e';
      state = QuranState.error;
    }
    notifyListeners();
  }

  Future<Map<String, dynamic>> _edition(String id) async {
    File? file;
    try {
      file = File('${(await _dir()).path}/${id.replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_')}.json');
      if (file.existsSync()) {
        try {
          return await compute(_decode, await file.readAsString());
        } catch (_) {
          file.deleteSync(); // corrupted cache: download again
        }
      }
    } catch (e) {
      debugPrint('quran cache unavailable: $e');
      file = null;
    }
    final r = await _http.get(Uri.parse('${AppConfig.quranApi}/quran/$id')).timeout(const Duration(minutes: 2));
    if (r.statusCode != 200) throw HttpException('HTTP ${r.statusCode} for $id');
    final body = utf8.decode(r.bodyBytes);
    final decoded = await compute(_decode, body);
    final surahs = decoded['surahs'];
    if (surahs is! List || surahs.length != 114) throw const FormatException('unexpected Quran data');
    try {
      await file?.writeAsString(jsonEncode(decoded));
    } catch (e) {
      debugPrint('quran cache write: $e'); // still usable, just not offline
    }
    return decoded;
  }

  static Map<String, dynamic> _decode(String s) {
    final j = jsonDecode(s) as Map<String, dynamic>;
    return (j['data'] as Map<String, dynamic>?) ?? j;
  }

  void _build(Map<String, dynamic> ar, Map<String, dynamic> az, Map<String, dynamic> ru) {
    final arS = (ar['surahs'] as List).cast<Map<String, dynamic>>();
    final azS = (az['surahs'] as List).cast<Map<String, dynamic>>();
    final ruS = (ru['surahs'] as List).cast<Map<String, dynamic>>();
    final s = <Surah>[];
    final all = <List<Ayah>>[];
    for (var i = 0; i < arS.length; i++) {
      final m = arS[i];
      final n = m['number'] as int;
      final arA = (m['ayahs'] as List).cast<Map<String, dynamic>>();
      final azA = (azS[i]['ayahs'] as List).cast<Map<String, dynamic>>();
      final ruA = (ruS[i]['ayahs'] as List).cast<Map<String, dynamic>>();
      s.add(
        Surah(
          n,
          '${m['name']}',
          '${m['englishName']}',
          '${m['englishNameTranslation']}',
          m['revelationType'] == 'Meccan',
          arA.length,
        ),
      );
      all.add([
        for (var k = 0; k < arA.length; k++)
          Ayah(
            n,
            arA[k]['numberInSurah'] as int,
            cleanArabic(n, arA[k]['numberInSurah'] as int, '${arA[k]['text']}'),
            k < azA.length ? '${azA[k]['text']}' : null,
            k < ruA.length ? '${ruA[k]['text']}' : null,
          ),
      ]);
    }
    surahs = s;
    _ayahs = all;
  }

  /// The Uthmani text prefixes ayah 1 of every surah (except 1 and 9) with the
  /// basmala. It is shown as a separate header instead.
  @visibleForTesting
  static String cleanArabic(int surah, int ayah, String text) {
    var t = text.replaceAll('﻿', '').trim();
    if (ayah == 1 && surah != 1 && surah != 9 && t.startsWith(bismillah)) {
      t = t.substring(bismillah.length).trim();
    }
    return t;
  }

  /// Removes downloaded files (used when editions change in remote config).
  Future<void> clearCache() async {
    final d = await _dir();
    if (d.existsSync()) d.deleteSync(recursive: true);
    state = QuranState.idle;
    _editionsKey = '';
  }
}
