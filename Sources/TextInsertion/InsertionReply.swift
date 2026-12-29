/// The input method's answer to one text.
public enum InsertionReply: UInt8, Sendable {
  /// The text was handed to the focused text field.
  case inserted = 1
  /// No text field has focus.
  case noTextField = 2
  /// Secure input was active when the text arrived.
  case blockedBySecureInput = 3
}
