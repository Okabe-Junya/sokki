/// Why an update check produced no answer.
public enum UpdateCheckError: Error, Equatable {
  /// GitHub answered with something other than 200; `nil` if it was not an HTTP response.
  case unexpectedStatus(Int?)
  /// The latest release's tag is not a version.
  case unreadableTag(String)
}
