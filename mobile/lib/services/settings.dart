import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../l10n.dart';

class SavedLocation {
  final double lat;
  final double lng;
  final String name;
  const SavedLocation(this.lat, this.lng, this.name);

  Map<String, dynamic> toJson() => {'lat': lat, 'lng': lng, 'name': name};
  factory SavedLocation.fromJson(Map<String, dynamic> j) =>
      SavedLocation((j['lat'] as num).toDouble(), (j['lng'] as num).toDouble(), j['name'] as String? ?? '');
}

class Bookmark {
  final int surah;
  final int ayah;
  const Bookmark(this.surah, this.ayah);
  String get key => '$surah:$ayah';
  static Bookmark? parse(String s) {
    final p = s.split(':');
    if (p.length != 2) return null;
    final a = int.tryParse(p[0]), b = int.tryParse(p[1]);
    return a == null || b == null ? null : Bookmark(a, b);
  }
}

/// All user preferences, persisted in SharedPreferences.
class Settings extends ChangeNotifier {
  final SharedPreferences _p;
  Settings(this._p);

  static Future<Settings> load() async => Settings(await SharedPreferences.getInstance());

  SharedPreferences get prefs => _p;

  // ---- Language & appearance ----
  String get language {
    final v = _p.getString('language');
    if (v != null && L10n.supported.contains(v)) return v;
    final sys = WidgetsBinding.instance.platformDispatcher.locale.languageCode;
    return sys == 'ru' ? 'ru' : 'az';
  }

  set language(String v) => _set(() => _p.setString('language', v));

  L10n get l10n => L10n(language);
  String t(String key) => l10n.t(key);

  ThemeMode get themeMode => ThemeMode.values.byName(_p.getString('theme') ?? 'system');
  set themeMode(ThemeMode m) => _set(() => _p.setString('theme', m.name));

  bool get showAz => _p.getBool('show_az') ?? (language == 'az');
  set showAz(bool v) => _set(() => _p.setBool('show_az', v));

  bool get showRu => _p.getBool('show_ru') ?? (language == 'ru');
  set showRu(bool v) => _set(() => _p.setBool('show_ru', v));

  double get arabicFontSize => _p.getDouble('arabic_font') ?? 26;
  set arabicFontSize(double v) => _set(() => _p.setDouble('arabic_font', v));

  String? get reciter => _p.getString('reciter');
  set reciter(String? v) => _set(() => v == null ? _p.remove('reciter') : _p.setString('reciter', v));

  bool get analyticsEnabled => _p.getBool('analytics') ?? true;
  set analyticsEnabled(bool v) => _set(() => _p.setBool('analytics', v));

  // ---- Prayer times ----
  String? get calcMethod => _p.getString('calc_method');
  set calcMethod(String? v) => _set(() => v == null ? _p.remove('calc_method') : _p.setString('calc_method', v));

  String? get madhab => _p.getString('madhab');
  set madhab(String? v) => _set(() => v == null ? _p.remove('madhab') : _p.setString('madhab', v));

  SavedLocation? get location {
    final s = _p.getString('location');
    if (s == null) return null;
    try {
      return SavedLocation.fromJson(jsonDecode(s) as Map<String, dynamic>);
    } catch (_) {
      return null;
    }
  }

  set location(SavedLocation? v) =>
      _set(() => v == null ? _p.remove('location') : _p.setString('location', jsonEncode(v.toJson())));

  bool get remindersEnabled => _p.getBool('reminders') ?? true;
  set remindersEnabled(bool v) => _set(() => _p.setBool('reminders', v));

  /// Per-prayer reminder switch (fajr, dhuhr, asr, maghrib, isha).
  bool reminderFor(String prayer) => _p.getBool('reminder_$prayer') ?? true;
  void setReminderFor(String prayer, bool v) => _set(() => _p.setBool('reminder_$prayer', v));

  /// Minutes before the prayer time (0 = exactly at the time).
  int get reminderOffset => _p.getInt('reminder_offset') ?? 0;
  set reminderOffset(int v) => _set(() => _p.setInt('reminder_offset', v));

  // ---- Reading ----
  List<Bookmark> get bookmarks =>
      (_p.getStringList('bookmarks') ?? const []).map(Bookmark.parse).whereType<Bookmark>().toList();

  bool isBookmarked(int surah, int ayah) => (_p.getStringList('bookmarks') ?? const []).contains('$surah:$ayah');

  /// Returns true if the ayah is bookmarked after the call.
  bool toggleBookmark(int surah, int ayah) {
    final list = List<String>.from(_p.getStringList('bookmarks') ?? const []);
    final key = '$surah:$ayah';
    final added = !list.remove(key);
    if (added) list.insert(0, key);
    _set(() => _p.setStringList('bookmarks', list));
    return added;
  }

  Bookmark? get lastRead => Bookmark.parse(_p.getString('last_read') ?? '');
  set lastRead(Bookmark? b) {
    if (b == null) return;
    // No notifyListeners: updated while scrolling, must stay cheap.
    _p.setString('last_read', b.key);
  }

  void _set(Future<bool> Function() write) {
    write();
    notifyListeners();
  }
}
