/// What `TextInserter.insert(_:)` did with the text.
public enum InsertionOutcome: Sendable, Equatable {
  /// The input method handed the text to the focused text field.
  case inserted
  /// No text field that accepts an input method has focus.
  case noTextField
  /// The input method is not enabled or did not answer.
  case inputMethodUnavailable
  /// Secure input was active (password field, Terminal "Secure Keyboard Entry").
  case blockedBySecureInput
}
