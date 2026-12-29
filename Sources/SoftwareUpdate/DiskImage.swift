import Foundation

/// Mounts disk images with `hdiutil`; no framework offers this.
enum DiskImage {
  private static let tool = URL(filePath: "/usr/bin/hdiutil")

  /// Mounts `image` read-only and out of Finder's sight at `mountPoint` while `body` runs.
  static func withMounted<Result>(
    _ image: URL, at mountPoint: URL, _ body: (URL) throws -> Result
  ) throws -> Result {
    try hdiutil([
      "attach", image.path, "-mountpoint", mountPoint.path,
      "-readonly", "-nobrowse", "-noautoopen", "-quiet",
    ])
    defer { try? hdiutil(["detach", mountPoint.path, "-force", "-quiet"]) }
    return try body(mountPoint)
  }

  static func hdiutil(_ arguments: [String]) throws {
    let process = Process()
    process.executableURL = tool
    process.arguments = arguments
    process.standardOutput = FileHandle.nullDevice
    process.standardError = FileHandle.nullDevice
    try process.run()
    process.waitUntilExit()
    guard process.terminationStatus == 0 else {
      throw UpdateInstallError.diskImage(process.terminationStatus)
    }
  }
}
