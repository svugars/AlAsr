/// Sounds that can be chosen for the azan notification.
///
/// Recorded azans are shipped three times:
///   * `android/app/src/main/res/raw/<id>.mp3` — full length, played by Android
///   * `assets/azan/<id>.caf` — first 30 s (iOS limit), copied to Library/Sounds on start
///   * `assets/azan/<id>_preview.mp3` — 30 s preview played inside the app
/// To add one, create the three files (see README) and add an entry to [bundledAzans].
class AzanSound {
  final String id;
  final String? androidRaw;
  final String? iosFile;
  final String? previewAsset;
  const AzanSound._(this.id, {this.androidRaw, this.iosFile, this.previewAsset});

  const AzanSound.bundled(String id)
    : this._(id, androidRaw: id, iosFile: '$id.caf', previewAsset: 'assets/azan/${id}_preview.mp3');

  static const system = AzanSound._('system');
  static const vibrate = AzanSound._('vibrate');
  static const silent = AzanSound._('silent');

  /// The user's own file (see SoundService); its paths live in Settings.
  static const custom = AzanSound._('custom');

  bool get isBundled => androidRaw != null;

  /// Localized label: l10n key `sound_<id>`.
  String label(String Function(String) t) => t('sound_$id');
}

/// Recorded azans shipped with the app.
const bundledAzans = <AzanSound>[
  AzanSound.bundled('azan_krasivyy'),
  AzanSound.bundled('azan_prekrasnyy'),
  AzanSound.bundled('azan_short'),
];

const allAzanSounds = <AzanSound>[
  ...bundledAzans,
  AzanSound.system,
  AzanSound.vibrate,
  AzanSound.silent,
  AzanSound.custom,
];

/// Default sound for new installs.
const defaultAzanSound = 'azan_krasivyy';

AzanSound azanSoundById(String id) =>
    allAzanSounds.firstWhere((s) => s.id == id, orElse: () => azanSoundById(defaultAzanSound));
