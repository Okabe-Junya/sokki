import Foundation

/// Asks GitHub which release is the latest. This is the only network request
/// the app makes, and it runs only when the user asks for it (ADR 16).
public struct UpdateChecker: Sendable {
  /// Performs one HTTP request.
  public typealias Fetch = @Sendable (URLRequest) async throws -> (Data, URLResponse)

  /// The page a user downloads the latest release from.
  public static let releasePage = url("https://github.com/Okabe-Junya/sokki/releases/latest")

  private static let endpoint = url(
    "https://api.github.com/repos/Okabe-Junya/sokki/releases/latest")
  private static let downloadName = "Sokki.dmg"
  private static let timeoutSeconds: TimeInterval = 15
  private static let okStatus = 200

  private let fetch: Fetch

  /// Creates a checker; `fetch` defaults to a session that keeps no cookies or cache.
  public init(
    fetch: @escaping Fetch = { try await URLSession(configuration: .ephemeral).data(for: $0) }
  ) {
    self.fetch = fetch
  }

  private static func url(_ string: String) -> URL {
    guard let url = URL(string: string) else { fatalError("invalid URL \(string)") }
    return url
  }

  /// Compares the latest release with `current`.
  public func check(current: Version) async throws -> UpdateStatus {
    var request = URLRequest(url: Self.endpoint, timeoutInterval: Self.timeoutSeconds)
    request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
    // The defaults carry the build number, the macOS version, and the user's languages.
    request.setValue("Sokki", forHTTPHeaderField: "User-Agent")
    request.setValue("en", forHTTPHeaderField: "Accept-Language")
    let (data, response) = try await fetch(request)
    let status = (response as? HTTPURLResponse)?.statusCode
    guard status == Self.okStatus else { throw UpdateCheckError.unexpectedStatus(status) }
    let release = try JSONDecoder().decode(Release.self, from: data)
    guard let latest = Version(release.tagName) else {
      throw UpdateCheckError.unreadableTag(release.tagName)
    }
    // A release published outside the Release workflow has no image to install.
    let installable = release.assets.contains { $0.name == Self.downloadName }
    return installable && latest > current ? .available(latest) : .upToDate
  }
}
