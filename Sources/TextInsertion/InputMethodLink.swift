import Foundation

/// What the app and its input method have to agree on.
enum InputMethodLink {
  static let appIdentifier = "dev.junya.sokki"
  // macOS only accepts input methods whose identifier contains "inputmethod".
  static let inputMethodIdentifier = "dev.junya.inputmethod.Sokki"

  static let timeoutSeconds = 2

  static var socketPath: String {
    URL.applicationSupportDirectory.appending(path: "Sokki/input-method.sock").path
  }
}
