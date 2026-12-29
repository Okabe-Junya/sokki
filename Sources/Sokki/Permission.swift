import AppKit
import AudioCapture
import HotkeyKit
import TextInsertion

/// What the user has to allow before Sokki works, with the System Settings pane for each.
enum Permission: String, CaseIterable {
  case microphone = "microphone"
  case inputMonitoring = "inputMonitoring"
  case inputMethod = "inputMethod"

  @MainActor static var missing: [Self] {
    Self.allCases.filter { !$0.isGranted }
  }

  var title: String {
    switch self {
    case .microphone: "Microphone"
    case .inputMonitoring: "Input Monitoring"
    case .inputMethod: "Input Method"
    }
  }

  /// One line, shown next to the checkbox, saying what the permission is used for.
  var reason: String {
    switch self {
    case .microphone: "Records your voice only while the hotkey is held."
    case .inputMonitoring: "Notices the hotkey going down and up in any app."
    case .inputMethod: "Types the text into the app you are using, next to your keyboard."
    }
  }

  @MainActor var isGranted: Bool {
    switch self {
    case .microphone: AudioRecorder.hasMicrophoneAccess()
    case .inputMonitoring: HotkeyMonitor.hasInputMonitoringAccess()
    case .inputMethod: InputMethodInstaller.isEnabled
    }
  }

  private var settingsURL: URL {
    let pane: String
    switch self {
    case .microphone: pane = "com.apple.preference.security?Privacy_Microphone"
    case .inputMonitoring: pane = "com.apple.preference.security?Privacy_ListenEvent"
    case .inputMethod: pane = "com.apple.Keyboard-Settings.extension"
    }
    guard let url = URL(string: "x-apple.systempreferences:\(pane)")
    else { fatalError("invalid System Settings URL for pane \(pane)") }
    return url
  }

  /// Takes the user to the place in System Settings where this can be allowed.
  @MainActor
  func openSettings() {
    // The Keyboard pane has no switch for this; it only asks when the app requests it.
    if self == .inputMethod, (try? InputMethodInstaller.requestEnabling()) != nil { return }
    NSWorkspace.shared.open(settingsURL)
  }
}
