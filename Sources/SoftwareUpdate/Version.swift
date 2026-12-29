/// A release version such as `0.4.1`.
public struct Version: Comparable, Sendable, CustomStringConvertible {
  private let components: [Int]

  public var description: String {
    components.map(String.init).joined(separator: ".")
  }

  /// Parses `0.4.1` or `v0.4.1`. Anything else is `nil`, including the
  /// `git describe` string of a build between releases (`0.4.1-3-gc57a646`).
  public init?(_ string: String) {
    guard let match = string.wholeMatch(of: /v?(\d+)\.(\d+)\.(\d+)/),
      let major = Int(match.1), let minor = Int(match.2), let patch = Int(match.3)
    else { return nil }
    components = [major, minor, patch]
  }

  public static func < (lhs: Self, rhs: Self) -> Bool {
    lhs.components.lexicographicallyPrecedes(rhs.components)
  }
}
