import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

import 'azan_sounds.dart';
import 'settings.dart';

enum CustomSoundError { cancelled, unsupported, failed }

/// Bundled and user-provided azan sounds on the device.
class SoundService {
  static const _channel = MethodChannel('alasr/sounds');
  static const allowedExtensions = ['mp3', 'wav'];

  /// iOS only plays notification sounds from the bundle or Library/Sounds.
  /// The bundled .caf files ship as Flutter assets and are copied there once.
  static Future<void> installIosSounds() async {
    if (kIsWeb || !Platform.isIOS) return;
    try {
      final dir = Directory('${(await getLibraryDirectory()).path}/Sounds');
      if (!dir.existsSync()) dir.createSync(recursive: true);
      for (final s in bundledAzans) {
        final f = File('${dir.path}/${s.iosFile}');
        if (f.existsSync()) continue;
        final data = await rootBundle.load('assets/azan/${s.iosFile}');
        await f.writeAsBytes(data.buffer.asUint8List(), flush: true);
      }
    } catch (e) {
      debugPrint('install iOS sounds: $e');
    }
  }

  /// Lets the user pick an MP3/WAV file and prepares it as the custom azan.
  /// Returns null on success.
  static Future<CustomSoundError?> pickCustom(Settings s) async {
    final picked = await FilePicker.pickFile(type: FileType.custom, allowedExtensions: allowedExtensions);
    if (picked == null) return CustomSoundError.cancelled;
    final ext = picked.name.split('.').last.toLowerCase();
    if (!allowedExtensions.contains(ext)) return CustomSoundError.unsupported;
    try {
      final dir = Directory('${(await getApplicationSupportDirectory()).path}/sounds');
      if (!dir.existsSync()) dir.createSync(recursive: true);
      final version = s.customSoundVersion + 1;
      final dest = File('${dir.path}/custom_azan_$version.$ext');
      // Works for file:// and content:// sources alike.
      await dest.writeAsBytes(await picked.xFile.readAsBytes(), flush: true);

      String? iosFile;
      if (Platform.isIOS) {
        iosFile = await _channel.invokeMethod<String>('prepareIosSound', {
          'path': dest.path,
          'name': 'custom_azan_$version',
        });
      }
      // Remove the previous custom file.
      final old = s.customSoundPath;
      if (old != null && old != dest.path) {
        try {
          File(old).deleteSync();
        } catch (_) {}
      }
      s.setCustomSound(path: dest.path, name: picked.name, version: version, iosFile: iosFile);
      return null;
    } catch (e) {
      debugPrint('custom sound: $e');
      return CustomSoundError.failed;
    }
  }

  /// content:// URI for the custom file on Android (see MainActivity.kt).
  static Future<String?> androidUri(String path) async {
    try {
      return await _channel.invokeMethod<String>('contentUri', {'path': path});
    } catch (e) {
      debugPrint('content uri: $e');
      return null;
    }
  }

  /// Source for previewing [sound] inside the app, or null when there is nothing to play.
  static String? previewSource(AzanSound sound, Settings s) {
    if (sound.previewAsset != null) return 'asset:///${sound.previewAsset}';
    if (sound == AzanSound.custom && s.customSoundPath != null) return Uri.file(s.customSoundPath!).toString();
    return null;
  }
}
