import Flutter
import UIKit
import AVFoundation

@main
@objc class AppDelegate: FlutterAppDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    // Configure audio session for background playback
    let audioSession = AVAudioSession.sharedInstance()
    do {
      // Set category to playback with options for background audio and mixing
      try audioSession.setCategory(.playback, mode: .default, options: [.mixWithOthers, .allowAirPlay, .allowBluetooth, .allowBluetoothA2DP])
      try audioSession.setActive(true)
      print("✓ Audio session configured successfully")
    } catch {
      print("❌ Failed to configure audio session: \(error.localizedDescription)")
    }
    
    GeneratedPluginRegistrant.register(with: self)
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }
  
  // Handle audio interruptions (phone calls, alarms, etc.)
  override func applicationWillResignActive(_ application: UIApplication) {
    // Notifications are handled by audio_service plugin
  }
  
  override func applicationDidBecomeActive(_ application: UIApplication) {
    // Reactivate audio session if needed
    let audioSession = AVAudioSession.sharedInstance()
    do {
      try audioSession.setActive(true)
    } catch {
      print("❌ Failed to reactivate audio session: \(error.localizedDescription)")
    }
  }
}
