/// Sounds that can be chosen for the azan notification.
///
/// To add a recorded azan (max. 30 s for iOS):
///   1. Android: put `azan_makkah.mp3` into `android/app/src/main/res/raw/`
///   2. iOS: convert to `azan_makkah.caf` and add it to the Runner target in Xcode
///   3. Add an entry to [bundledAzans] below, e.g.
///      AzanSound.bundled('azan_makkah', 'Makkah', androidRaw: 'azan_makkah', iosFile: 'azan_makkah.caf'),
class AzanSound {
  final String id;
  final String? name; // display name for bundled sounds; built-ins are localized
  final String? androidRaw;
  final String? iosFile;
  const AzanSound._(this.id, this.name, this.androidRaw, this.iosFile);

  const AzanSound.bundled(String id, String name, {required String androidRaw, required String iosFile})
    : this._(id, name, androidRaw, iosFile);

  static const system = AzanSound._('system', null, null, null);
  static const vibrate = AzanSound._('vibrate', null, null, null);
  static const silent = AzanSound._('silent', null, null, null);

  bool get isBundled => androidRaw != null;

  String label(String Function(String) t) => name ?? t('sound_$id');
}

/// Recorded azans shipped with the app (see instructions above).
const bundledAzans = <AzanSound>[];

const allAzanSounds = <AzanSound>[AzanSound.system, ...bundledAzans, AzanSound.vibrate, AzanSound.silent];

AzanSound azanSoundById(String id) => allAzanSounds.firstWhere((s) => s.id == id, orElse: () => AzanSound.system);
