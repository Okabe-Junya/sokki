/// The outcome of an update check.
public enum UpdateStatus: Equatable, Sendable {
  /// The latest release is not newer than the running version, or has nothing to install.
  case upToDate
  /// A newer release with a disk image has been published.
  case available(Version)
}
