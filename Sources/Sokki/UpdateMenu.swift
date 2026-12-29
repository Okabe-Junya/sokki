import AppKit
import SoftwareUpdate
import os

/// The "Check for Updates…" menu item. Nothing is requested until the user
/// picks it (ADR 16); each answer replaces the item's title and what the next pick does.
@MainActor
final class UpdateMenu: NSObject {
  private enum Step {
    case check
    case install(Version)
    case openReleasePage
  }

  let item = NSMenuItem(title: "Check for Updates…", action: nil, keyEquivalent: "")

  private let logger = Logger(subsystem: "dev.junya.sokki", category: "update")
  private let checker = UpdateChecker()
  private let installer = UpdateInstaller()
  private let current = Version(ActivityEntry.version)
  private var next = Step.check

  override init() {
    super.init()
    item.target = self
    item.action = #selector(activate)
    // A build between releases has no version to compare.
    item.isHidden = current == nil
  }

  @objc private func activate() {
    switch next {
    case .check: check()
    case .install(let version): install(version)
    case .openReleasePage: NSWorkspace.shared.open(UpdateChecker.releasePage)
    }
  }

  private func check() {
    guard let current else { return }
    run(title: "Checking for Updates…") { [self] in
      do {
        switch try await checker.check(current: current) {
        case .upToDate:
          item.title = "Sokki \(current) Is Up to Date — Check Again"
        case .available(let latest) where installer != nil:
          next = .install(latest)
          item.title = "Install Sokki \(latest) and Relaunch"
        case .available(let latest):
          next = .openReleasePage
          item.title = "Download Sokki \(latest)…"
        }
      } catch {
        logger.error("update check: \(error)")
        item.title = "Update Check Failed — Try Again"
      }
    }
  }

  private func install(_ version: Version) {
    guard let installer, let identifier = Bundle.main.bundleIdentifier else { return }
    let app = Bundle.main.bundleURL
    run(title: "Installing Sokki \(version)…") { [self] in
      do {
        try await installer.install(version, replacing: app, identifier: identifier)
        relaunch(app)
      } catch {
        logger.error("update install: \(error)")
        next = .openReleasePage
        item.title = "Install Failed — Download Sokki \(version)…"
      }
    }
  }

  /// Shows `title` with the item disabled while `work` runs.
  private func run(title: String, _ work: @escaping @MainActor () async -> Void) {
    item.title = title
    item.action = nil
    Task {
      await work()
      item.action = #selector(activate)
    }
  }

  private func relaunch(_ app: URL) {
    let configuration = NSWorkspace.OpenConfiguration()
    configuration.createsNewApplicationInstance = true
    NSWorkspace.shared.openApplication(at: app, configuration: configuration) { _, _ in
      Task { @MainActor in NSApp.terminate(nil) }
    }
  }
}
