import AppKit
import ApplicationServices
import os

/// Inserts text at the caret of the frontmost application.
///
/// v1 uses clipboard paste only: save every pasteboard item → write the text
/// as a promise with transient / concealed markers → post ⌘V → treat the
/// target's read of the promise as a receipt → restore the saved items once
/// the receipt arrives (or after a bounded fallback delay) and nobody else has
/// changed the pasteboard in between.
public actor TextInserter {
  private enum PasteResult: Sendable {
    case pasted(PasteSession, postedAt: ContinuousClock.Instant)
    case blocked(InsertionOutcome)
  }

  private enum Target: Sendable {
    case wholeSession
    case app(pid_t)
    case notAllowed(name: String)
  }

  private static let logger = Logger(subsystem: "dev.junya.sokki", category: "insert")

  /// Whether macOS lets the user limit access to chosen apps (macOS 27.3 and later).
  public static var supportsPerAppAccess: Bool {
    AppAccess.isSupported
  }

  // Tail of the insert chain; each insert waits for the previous restoration.
  private var tail: Task<Void, Never>?

  /// Creates an inserter with no paste in flight.
  public init() {}

  /// Whether the user has granted Accessibility access, for the whole Mac or, where
  /// macOS supports it, for at least one app.
  public static func hasAccessibilityAccess() -> Bool {
    AXIsProcessTrusted()
  }

  /// Prompts the system dialog once; returns the current state.
  public static func requestAccessibilityAccess() -> Bool {
    // Literal value of kAXTrustedCheckOptionPrompt; the C global is not concurrency-safe in Swift 6.
    let options = ["AXTrustedCheckOptionPrompt": true] as CFDictionary
    return AXIsProcessTrustedWithOptions(options)
  }

  private static func eventTarget() async throws -> Target {
    guard AppAccess.isSupported else {
      guard AXIsProcessTrusted() else { throw InsertionError.accessibilityDenied }
      return .wholeSession
    }
    if AppAccess.isGrantedForAllApps() { return .wholeSession }
    let frontmost = await MainActor.run {
      NSWorkspace.shared.frontmostApplication.map { app in
        (pid: app.processIdentifier, id: app.bundleIdentifier, name: app.localizedName)
      }
    }
    guard let frontmost else { throw InsertionError.accessibilityDenied }
    guard let id = frontmost.id, AppAccess.request(bundleIdentifier: id) else {
      logger.info("no access to pid \(frontmost.pid)")
      return .notAllowed(name: frontmost.name ?? frontmost.id ?? "this app")
    }
    return .app(frontmost.pid)
  }

  private static func paste(_ text: String) async throws -> PasteResult {
    let target: pid_t?
    switch try await eventTarget() {
    case .wholeSession: target = nil
    case .app(let pid): target = pid
    case .notAllowed(let name): return .blocked(.appNotAllowed(name: name))
    }
    if SecureInput.isActive(in: target) { return .blocked(.blockedBySecureInput) }

    let session = await MainActor.run { PasteSession(text: text, pasteboard: .general) }
    do {
      try await KeyEvents.waitForModifierRelease()
      return .pasted(session, postedAt: try await KeyEvents.postCommandV(to: target))
    } catch {
      await session.restoreIfUnchanged()
      throw error
    }
  }

  /// Pastes `text` at the caret, waiting for any earlier insert's clipboard restore first.
  /// Returns once the target has read the text, or after the receipt timeout.
  public func insert(_ text: String) async throws -> InsertionOutcome {
    let previous = tail
    let paste = Task { () async throws -> PasteResult in
      await previous?.value
      return try await Self.paste(text)
    }
    let receipt = Task { () async -> Bool in
      guard case .pasted(let session, let postedAt)? = try? await paste.value else { return false }
      return await session.waitForReceipt(postedAt: postedAt)
    }
    tail = Task {
      guard case .pasted(let session, _)? = try? await paste.value else { return }
      await session.finish(afterReceipt: await receipt.value)
    }
    switch try await paste.value {
    case .pasted: return await receipt.value ? .pasted : .unread
    case .blocked(let outcome): return outcome
    }
  }
}
