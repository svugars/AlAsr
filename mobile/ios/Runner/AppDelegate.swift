import AVFoundation
import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    // Show prayer reminders while the app is in the foreground (flutter_local_notifications)
    UNUserNotificationCenter.current().delegate = self as? UNUserNotificationCenterDelegate
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)

    let registrar: FlutterPluginRegistrar? = engineBridge.pluginRegistry.registrar(forPlugin: "AlAsrSounds")
    guard let messenger = registrar?.messenger() else { return }
    let channel = FlutterMethodChannel(name: "alasr/sounds", binaryMessenger: messenger)
    channel.setMethodCallHandler { call, result in
      guard call.method == "prepareIosSound",
            let args = call.arguments as? [String: Any],
            let path = args["path"] as? String,
            let name = args["name"] as? String else {
        result(FlutterMethodNotImplemented)
        return
      }
      DispatchQueue.global(qos: .userInitiated).async {
        do {
          let file = try NotificationSoundConverter.convert(path: path, name: name)
          DispatchQueue.main.async { result(file) }
        } catch {
          DispatchQueue.main.async {
            result(FlutterError(code: "convert", message: error.localizedDescription, details: nil))
          }
        }
      }
    }
  }
}

/// iOS plays notification sounds only from the app bundle or Library/Sounds, only
/// in PCM/IMA4 formats (caf, wav, aiff) and only up to 30 seconds. This converts any
/// file AVFoundation can read (mp3, wav, m4a…) into a 16-bit PCM .caf of max. 29.5 s.
enum NotificationSoundConverter {
  static func soundsDirectory() throws -> URL {
    let lib = FileManager.default.urls(for: .libraryDirectory, in: .userDomainMask)[0]
    let dir = lib.appendingPathComponent("Sounds", isDirectory: true)
    try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    return dir
  }

  static func convert(path: String, name: String) throws -> String {
    let input = try AVAudioFile(forReading: URL(fileURLWithPath: path))
    let format = input.processingFormat
    let outURL = try soundsDirectory().appendingPathComponent("\(name).caf")
    try? FileManager.default.removeItem(at: outURL)

    let settings: [String: Any] = [
      AVFormatIDKey: kAudioFormatLinearPCM,
      AVSampleRateKey: format.sampleRate,
      AVNumberOfChannelsKey: format.channelCount,
      AVLinearPCMBitDepthKey: 16,
      AVLinearPCMIsFloatKey: false,
      AVLinearPCMIsBigEndianKey: false,
    ]
    let output = try AVAudioFile(
      forWriting: outURL, settings: settings,
      commonFormat: format.commonFormat, interleaved: format.isInterleaved)

    let maxFrames = AVAudioFramePosition(29.5 * format.sampleRate)
    var remaining = min(input.length, maxFrames)
    let chunk: AVAudioFrameCount = 8192
    guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: chunk) else {
      throw NSError(domain: "alasr", code: 1, userInfo: [NSLocalizedDescriptionKey: "buffer"])
    }
    while remaining > 0 {
      let toRead = AVAudioFrameCount(min(AVAudioFramePosition(chunk), remaining))
      try input.read(into: buffer, frameCount: toRead)
      if buffer.frameLength == 0 { break }
      try output.write(from: buffer)
      remaining -= AVAudioFramePosition(buffer.frameLength)
    }
    return outURL.lastPathComponent
  }

}
