import Darwin

/// What the app and its input method have to agree on.
enum InputMethodLink {
  typealias Trust = @Sendable (audit_token_t) -> Bool

  static let appIdentifier = "dev.junya.sokki"
  // macOS only accepts input methods whose identifier contains "inputmethod".
  static let inputMethodIdentifier = "dev.junya.inputmethod.Sokki"
  static let serviceName = "dev.junya.inputmethod.Sokki.text"

  static let timeoutMs: UInt32 = 2_000

  static let trustsApp: Trust = { PeerSignature.matches($0, identifier: appIdentifier) }
  static let trustsInputMethod: Trust = { sender in
    PeerSignature.matches(sender, identifier: inputMethodIdentifier)
  }
}
