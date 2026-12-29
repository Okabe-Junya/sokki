import Foundation

/// Downloads a release and puts it in place of the running app (ADR 16).
/// Gatekeeper does not examine files the app fetches itself, so nothing is
/// installed unless the team that signed the running app also signed it.
public struct UpdateInstaller: Sendable {
  private static let imageName = "Sokki.dmg"
  private static let appName = "Sokki.app"
  private static let timeoutSeconds: TimeInterval = 60
  private static let okStatus = 200

  private let team: String

  /// `nil` when no team signed the running app, as in ad-hoc and self-signed builds:
  /// there is then nobody an update could be checked against.
  public init?() {
    guard let signer = CodeSignature.teamOfRunningApp() else { return nil }
    self.init(team: signer)
  }

  /// `nil` unless `team` has the shape of a Team ID, which keeps it inert inside a requirement.
  init?(team: String) {
    guard !team.isEmpty, team.allSatisfy({ $0.isASCII && ($0.isLetter || $0.isNumber) })
    else { return nil }
    self.team = team
  }

  static func imageURL(for version: Version) -> URL {
    UpdateChecker.url(
      "https://github.com/Okabe-Junya/sokki/releases/download/v\(version)/\(imageName)")
  }

  /// Replaces the app at `app`, whose bundle identifier is `identifier`, with release `version`.
  public func install(_ version: Version, replacing app: URL, identifier: String) async throws {
    let manager = FileManager.default
    // On the app's volume, so the final replacement is a rename.
    let work = try manager.url(
      for: .itemReplacementDirectory, in: .userDomainMask, appropriateFor: app, create: true)
    defer { try? manager.removeItem(at: work) }

    let image = work.appending(path: Self.imageName)
    try await download(version, to: image)
    try CodeSignature.verify(image, meets: CodeSignature.requirement(team: team))

    let mountPoint = work.appending(path: "mount")
    let staged = work.appending(path: Self.appName)
    try manager.createDirectory(at: mountPoint, withIntermediateDirectories: false)
    try DiskImage.withMounted(image, at: mountPoint) { volume in
      try manager.copyItem(at: volume.appending(path: Self.appName), to: staged)
    }
    // The copy is what gets installed, so the copy is what gets verified.
    try CodeSignature.verify(
      staged, meets: CodeSignature.requirement(team: team, identifier: identifier))
    let stagedVersion =
      Bundle(url: staged)?.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String
    guard stagedVersion.flatMap(Version.init) == version else {
      throw UpdateInstallError.unexpectedVersion(stagedVersion)
    }
    _ = try manager.replaceItemAt(app, withItemAt: staged)
  }

  private func download(_ version: Version, to destination: URL) async throws {
    let request = UpdateChecker.request(
      Self.imageURL(for: version), timeout: Self.timeoutSeconds)
    let (file, response) = try await URLSession(configuration: .ephemeral).download(for: request)
    let status = (response as? HTTPURLResponse)?.statusCode
    guard status == Self.okStatus else { throw UpdateInstallError.unexpectedStatus(status) }
    try FileManager.default.moveItem(at: file, to: destination)
  }
}
