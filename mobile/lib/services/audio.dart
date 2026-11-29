import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';

import 'quran.dart';

/// Plays Quran recitation ayah by ayah. `playFrom(..., continuous: true)`
/// keeps going to the next ayah until the end of the surah.
class AyahPlayer extends ChangeNotifier {
  final AudioPlayer _player = AudioPlayer();
  StreamSubscription<PlayerState>? _sub;

  List<Ayah> _queue = const [];
  int _index = -1;
  bool _continuous = false;
  String _reciter = '';
  bool loading = false;
  String? error;

  /// Called for every ayah that starts playing (used for statistics).
  void Function(Ayah ayah, String reciter)? onAyahStart;

  AyahPlayer() {
    _sub = _player.playerStateStream.listen((s) {
      final wasLoading = loading;
      loading = s.processingState == ProcessingState.loading || s.processingState == ProcessingState.buffering;
      if (s.processingState == ProcessingState.completed) {
        _next();
      } else if (wasLoading != loading) {
        notifyListeners();
      }
    });
  }

  Ayah? get current => _index >= 0 && _index < _queue.length ? _queue[_index] : null;
  bool get isPlaying => _player.playing && current != null;
  bool isCurrent(Ayah a) => current?.surah == a.surah && current?.number == a.number;

  Future<void> playFrom(List<Ayah> ayahs, int index, String reciter, {bool continuous = false}) async {
    _queue = ayahs;
    _index = index;
    _continuous = continuous;
    _reciter = reciter;
    await _playCurrent();
  }

  Future<void> _playCurrent() async {
    final a = current;
    if (a == null) return stop();
    error = null;
    notifyListeners();
    try {
      await _player.setUrl(a.audioUrl(_reciter));
      onAyahStart?.call(a, _reciter);
      unawaited(_player.play());
    } catch (e) {
      debugPrint('audio: $e');
      error = '$e';
      _index = -1;
      notifyListeners();
    }
  }

  void _next() {
    if (_continuous && _index + 1 < _queue.length) {
      _index++;
      _playCurrent();
    } else {
      stop();
    }
  }

  Future<void> toggle(List<Ayah> ayahs, int index, String reciter) async {
    if (isCurrent(ayahs[index]) && _player.playing) return stop();
    return playFrom(ayahs, index, reciter);
  }

  Future<void> stop() async {
    _index = -1;
    _continuous = false;
    await _player.stop();
    notifyListeners();
  }

  @override
  void dispose() {
    _sub?.cancel();
    _player.dispose();
    super.dispose();
  }
}
