import AVFoundation
import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  private var sounds: GallerySounds?

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    sounds = GallerySounds(messenger: engineBridge.applicationRegistrar.messenger())
  }
}

/// Plays the short sounds of the package. See lib/media/gallery_sounds.dart.
final class GallerySounds {
  private let channel: FlutterMethodChannel
  /// The start of the audio session can take some time, thus no call of the player is on the main thread.
  private let queue = DispatchQueue(label: "monorithm_gallery.sounds", qos: .userInteractive)
  private var players: [String: AVAudioPlayer] = [:]
  /// The number of the last start of each sound.
  private var starts: [String: Int] = [:]

  init(messenger: FlutterBinaryMessenger) {
    channel = FlutterMethodChannel(name: "monorithm_gallery/sounds", binaryMessenger: messenger)
    channel.setMethodCallHandler { [weak self] call, result in
      self?.queue.async {
        var answer: FlutterError?
        do {
          try self?.handle(call)
        } catch {
          answer = FlutterError(code: "sound", message: error.localizedDescription, details: nil)
        }
        DispatchQueue.main.async { result(answer) }
      }
    }
  }

  private func handle(_ call: FlutterMethodCall) throws {
    guard let values = call.arguments as? [String: Any], let name = values["name"] as? String else { return }
    switch call.method {
    case "load":
      guard let file = values["file"] as? FlutterStandardTypedData else { return }
      // The silent switch of the phone stops the sounds, and the music of the user continues.
      if players.isEmpty { try AVAudioSession.sharedInstance().setCategory(.ambient) }
      let player = try AVAudioPlayer(data: file.data, fileTypeHint: AVFileType.wav.rawValue)
      player.prepareToPlay()
      players[name] = player
    case "play":
      guard let player = players[name] else { return }
      starts[name] = values["start"] as? Int
      player.stop()
      player.currentTime = 0
      player.volume = 1
      player.numberOfLoops = values["loops"] as? Bool == true ? -1 : 0
      player.play()
    case "stop":
      let start = values["start"] as? Int
      guard let player = players[name], starts[name] == start else { return }
      let fade = Double(values["fade"] as? Int ?? 0) / 1000
      player.setVolume(0, fadeDuration: fade)
      queue.asyncAfter(deadline: .now() + fade) { [weak self] in
        guard self?.starts[name] == start else { return }
        player.stop()
        // The next start has no delay.
        player.prepareToPlay()
      }
    default:
      break
    }
  }
}
