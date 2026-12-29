import ApplicationServices

/// Asks macOS which apps the user lets Sokki control (macOS 27.3 and later).
enum AppAccess {
  static var isSupported: Bool {
    if #available(macOS 27.3, *) { true } else { false }
  }

  static func isGrantedForAllApps() -> Bool {
    guard let allApps = constant("kAXTrustedCheckTargetAllApplications") else { return false }
    return isTrusted(for: allApps, prompting: false)
  }

  /// Returns the current state. macOS may show a dialog if access is missing, but shows
  /// none once the user has limited Sokki to chosen apps.
  static func request(bundleIdentifier: String) -> Bool {
    isTrusted(for: bundleIdentifier as CFString, prompting: true)
  }

  private static func isTrusted(for target: CFString, prompting: Bool) -> Bool {
    guard let targetKey = constant("kAXTrustedCheckOptionTargetBundleIdentifier") else {
      return false
    }
    let options: [CFString: Any] = [
      targetKey: target, "AXTrustedCheckOptionPrompt" as CFString: prompting,
    ]
    return AXIsProcessTrustedWithOptions(options as CFDictionary)
  }

  // Looked up at run time because only the macOS 27.3 SDK declares these constants,
  // and Sokki also builds with Xcode 26.
  private static func constant(_ name: String) -> CFString? {
    dlsym(dlopen(nil, RTLD_NOW), name)?
      .assumingMemoryBound(to: Unmanaged<CFString>.self).pointee.takeUnretainedValue()
  }
}
