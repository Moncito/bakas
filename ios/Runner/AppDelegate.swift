import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    // Lets flutter_local_notifications show the daily reminder even while
    // Bakas is open.
    UNUserNotificationCenter.current().delegate = self as? UNUserNotificationCenterDelegate
    keepOutOfBackups()
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  /// Notes, moods, voice notes and photos never leave the phone unless
  /// shared (PROJECT_PLAN §5.1), so iCloud backups skip them too.
  private func keepOutOfBackups() {
    let files = FileManager.default
    for directory in [FileManager.SearchPathDirectory.documentDirectory, .applicationSupportDirectory] {
      do {
        var url = try files.url(
          for: directory, in: .userDomainMask, appropriateFor: nil, create: true)
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        try url.setResourceValues(values)
      } catch {
        NSLog("Bakas: couldn't keep \(directory) out of backups: \(error)")
      }
    }
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
  }
}
