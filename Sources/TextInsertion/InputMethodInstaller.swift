import AppKit
import Carbon.HIToolbox
import os

/// Installs the bundled input method for this user and turns it on.
@preconcurrency @MainActor
public enum InputMethodInstaller {
  private static let bundleName = "SokkiInputMethod.app"
  private static let logger = Logger(subsystem: "dev.junya.sokki", category: "install")

  private static var installedURL: URL {
    URL.libraryDirectory.appending(path: "Input Methods").appending(path: bundleName)
  }

  private static var source: TISInputSource? {
    let filter = [
      kTISPropertyInputSourceID as String: InputMethodLink.inputMethodIdentifier
    ]
    let sources = TISCreateInputSourceList(filter as CFDictionary, true)?.takeRetainedValue()
    return (sources as? [TISInputSource])?.first
  }

  /// Whether the user has allowed the input method.
  public static var isEnabled: Bool {
    source.map { flag(kTISPropertyInputSourceIsEnabled, of: $0) } ?? false
  }

  /// Copies the input method out of `app` if the installed one differs, and asks macOS to
  /// enable it, which the user has to confirm once.
  public static func install(from app: Bundle) throws {
    let bundled = app.bundleURL.appending(path: "Contents/Helpers").appending(path: bundleName)
    let manager = FileManager.default
    if !manager.contentsEqual(atPath: bundled.path, andPath: installedURL.path) {
      try replaceInstalled(with: bundled)
    }
    try check(TISRegisterInputSource(installedURL as CFURL))
    try requestEnabling()
    selectIfEnabled()
  }

  /// Has macOS open System Settings and ask the user to allow the input method.
  public static func requestEnabling() throws {
    if let source, !isEnabled { try check(TISEnableInputSource(source)) }
  }

  /// macOS runs a palette input method only while it is selected; the keyboard the user
  /// types with stays selected next to it.
  public static func selectIfEnabled() {
    guard let source, isEnabled, !flag(kTISPropertyInputSourceIsSelected, of: source) else {
      return
    }
    let status = TISSelectInputSource(source)
    if status != noErr { logger.error("selecting the input method failed: \(status)") }
  }

  private static func replaceInstalled(with bundled: URL) throws {
    if let source { TISDeselectInputSource(source) }
    let manager = FileManager.default
    let directory = installedURL.deletingLastPathComponent()
    try manager.createDirectory(at: directory, withIntermediateDirectories: true)
    let staging = try manager.url(
      for: .itemReplacementDirectory, in: .userDomainMask, appropriateFor: directory, create: true)
    defer { try? manager.removeItem(at: staging) }
    let copy = staging.appending(path: bundleName)
    try manager.copyItem(at: bundled, to: copy)
    _ = try manager.replaceItemAt(installedURL, withItemAt: copy)
    // Only now, so that a relaunch by the system starts the new version.
    for running in NSRunningApplication.runningApplications(
      withBundleIdentifier: InputMethodLink.inputMethodIdentifier)
    {
      running.forceTerminate()
    }
  }

  private static func flag(_ key: CFString, of source: TISInputSource) -> Bool {
    guard let value = TISGetInputSourceProperty(source, key) else { return false }
    return CFBooleanGetValue(Unmanaged<CFBoolean>.fromOpaque(value).takeUnretainedValue())
  }

  private static func check(_ status: OSStatus) throws {
    guard status == noErr else {
      throw NSError(domain: NSOSStatusErrorDomain, code: Int(status))
    }
  }
}
