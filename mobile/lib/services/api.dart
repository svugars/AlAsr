import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:http/http.dart' as http;
import 'package:package_info_plus/package_info_plus.dart';
import 'package:uuid/uuid.dart';

import '../config.dart';
import 'settings.dart';

class Announcement {
  final int id;
  final String title;
  final String body;
  const Announcement(this.id, this.title, this.body);
}

/// Talks to the AlAsr backend: anonymous device registration, usage events,
/// remote config and announcements. Every call is best-effort: the app keeps
/// working without the backend.
class Api extends ChangeNotifier {
  final Settings settings;
  final http.Client _http;
  Api(this.settings, {http.Client? client}) : _http = client ?? http.Client();

  static const _queueKey = 'event_queue';
  static const _configKey = 'remote_config';
  static const _maxQueue = 500;

  bool get enabled => AppConfig.apiBaseUrl.isNotEmpty;

  RemoteConfig _config = RemoteConfig.fallback;
  RemoteConfig get config => _config;

  List<Announcement> _announcements = const [];
  List<Announcement> get announcements => _announcements;

  bool _registered = false;
  Timer? _flushTimer;
  final List<Map<String, dynamic>> _queue = [];

  String get deviceId {
    var id = settings.prefs.getString('device_id');
    if (id == null) {
      id = const Uuid().v4();
      settings.prefs.setString('device_id', id);
    }
    return id;
  }

  Uri _u(String path, [Map<String, String>? q]) =>
      Uri.parse('${AppConfig.apiBaseUrl}/api/v1$path').replace(queryParameters: q);

  Future<void> init() async {
    // Cached remote config first, so the app starts with the last known values offline.
    final cached = settings.prefs.getString(_configKey);
    if (cached != null) {
      try {
        _config = RemoteConfig.fromJson(jsonDecode(cached) as Map<String, dynamic>);
      } catch (_) {}
    }
    final q = settings.prefs.getString(_queueKey);
    if (q != null) {
      try {
        _queue.addAll((jsonDecode(q) as List).cast<Map<String, dynamic>>());
      } catch (_) {}
    }
    if (!enabled) return;
    unawaited(_refresh());
    _flushTimer = Timer.periodic(const Duration(seconds: 30), (_) => flush());
  }

  Future<void> _refresh() async {
    await Future.wait([fetchConfig(), fetchAnnouncements(), _register()]);
    track('app_open');
    await flush();
  }

  Future<void> fetchConfig() async {
    try {
      final r = await _http.get(_u('/config')).timeout(const Duration(seconds: 10));
      if (r.statusCode == 200) {
        _config = RemoteConfig.fromJson(jsonDecode(r.body) as Map<String, dynamic>);
        settings.prefs.setString(_configKey, r.body);
        notifyListeners();
      }
    } catch (e) {
      debugPrint('config: $e');
    }
  }

  Future<void> fetchAnnouncements() async {
    if (!enabled) return;
    try {
      final r = await _http.get(_u('/announcements', {'lang': settings.language})).timeout(const Duration(seconds: 10));
      if (r.statusCode == 200) {
        final items = (jsonDecode(r.body)['items'] as List).cast<Map<String, dynamic>>();
        _announcements = [
          for (final a in items) Announcement(a['id'] as int, '${a['title'] ?? ''}', '${a['body'] ?? ''}'),
        ];
        notifyListeners();
      }
    } catch (e) {
      debugPrint('announcements: $e');
    }
  }

  Future<void> _register() async {
    if (!settings.analyticsEnabled) return;
    try {
      final info = await PackageInfo.fromPlatform();
      String? os, model;
      final platform = kIsWeb ? 'web' : (Platform.isAndroid ? 'android' : (Platform.isIOS ? 'ios' : 'other'));
      try {
        final di = DeviceInfoPlugin();
        if (platform == 'android') {
          final a = await di.androidInfo;
          os = a.version.release;
          model = '${a.manufacturer} ${a.model}';
        } else if (platform == 'ios') {
          final i = await di.iosInfo;
          os = i.systemVersion;
          model = i.utsname.machine;
        }
      } catch (e) {
        debugPrint('device info: $e');
      }
      String? tzName;
      try {
        tzName = (await FlutterTimezone.getLocalTimezone()).identifier;
      } catch (_) {}
      final locale = PlatformDispatcher.instance.locale;
      final r = await _http
          .post(
            _u('/devices/register'),
            headers: {'content-type': 'application/json'},
            body: jsonEncode({
              'deviceId': deviceId,
              'platform': platform,
              'osVersion': os,
              'appVersion': info.version,
              'language': settings.language,
              'country': locale.countryCode,
              'timezone': tzName,
              'deviceModel': model,
            }),
          )
          .timeout(const Duration(seconds: 10));
      _registered = r.statusCode == 200;
    } catch (e) {
      debugPrint('register: $e');
    }
  }

  /// Records a usage event. Events are batched and sent every 30 s.
  void track(String type, {int? surah, int? ayah, String? value}) {
    if (!enabled || !settings.analyticsEnabled) return;
    _queue.add({
      'type': type,
      'surah': ?surah,
      'ayah': ?ayah,
      'value': ?value,
      'ts': DateTime.now().toUtc().toIso8601String(),
    });
    if (_queue.length > _maxQueue) _queue.removeRange(0, _queue.length - _maxQueue);
    _persistQueue();
    if (_queue.length >= 20) flush();
  }

  bool _flushing = false;
  Future<void> flush() async {
    if (!enabled || _flushing || _queue.isEmpty) return;
    if (!settings.analyticsEnabled) {
      _queue.clear();
      _persistQueue();
      return;
    }
    if (!_registered) {
      await _register();
      if (!_registered) return;
    }
    _flushing = true;
    final batch = _queue.take(100).toList();
    try {
      final r = await _http
          .post(
            _u('/events'),
            headers: {'content-type': 'application/json'},
            body: jsonEncode({'deviceId': deviceId, 'events': batch}),
          )
          .timeout(const Duration(seconds: 15));
      if (r.statusCode == 200 || r.statusCode == 400) {
        _queue.removeRange(0, batch.length);
        _persistQueue();
      } else if (r.statusCode == 404) {
        _registered = false; // server lost the device: register again next time
      }
    } catch (e) {
      debugPrint('flush: $e');
    } finally {
      _flushing = false;
    }
  }

  void _persistQueue() => settings.prefs.setString(_queueKey, jsonEncode(_queue));

  @override
  void dispose() {
    _flushTimer?.cancel();
    super.dispose();
  }
}
