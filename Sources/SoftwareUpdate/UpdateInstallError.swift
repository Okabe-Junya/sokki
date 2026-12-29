/// Why an update was not installed.
public enum UpdateInstallError: Error, Equatable {
  /// The download answered with something other than 200; `nil` if it was not an HTTP response.
  case unexpectedStatus(Int?)
  /// The named item is unsigned, damaged, or signed by someone else.
  case signature(String)
  /// `hdiutil` exited with this status.
  case diskImage(Int32)
  /// The app in the disk image is not the version that was offered.
  case unexpectedVersion(String?)
}
