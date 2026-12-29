import AppKit
import SoftwareUpdate
import os

/// The "Check for Updates…" menu item. Nothing is requested until the user
/// picks it (ADR 16); the answer replaces the item's title.
@MainActor
final class UpdateMenu: NSObject {
  let item = NSMenuItem(title: "Check for Updates…", action: nil, keyEquivalent: "")

  private let logger = Logger(subsystem: "dev.junya.sokki", category: "update")
  private let checker = UpdateChecker()
  private let current = Version(ActivityEntry.version)
  private var updateAvailable = false

  override init() {
    super.init()
    item.target = self
    item.action = #selector(activate)
    // A build between releases has no version to compare.
    item.isHidden = current == nil
  }

  @objc private func activate() {
    if updateAvailable {
      NSWorkspace.shared.open(UpdateChecker.releasePage)
      return
    }
    guard let current else { return }
    item.title = "Checking for Updates…"
    item.action = nil
    Task {
      do {
        switch try await checker.check(current: current) {
        case .upToDate:
          item.title = "Sokki \(current) Is Up to Date — Check Again"
        case .available(let latest):
          updateAvailable = true
          item.title = "Download Sokki \(latest)…"
        }
      } catch {
        logger.error("update check: \(error)")
        item.title = "Update Check Failed — Try Again"
      }
      item.action = #selector(activate)
    }
  }
}
