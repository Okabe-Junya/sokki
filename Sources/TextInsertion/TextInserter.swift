import Carbon.HIToolbox
import Foundation
import os

/// Inserts text into the focused text field through Sokki's input method (ADR 17).
public final class TextInserter: Sendable {
  private let path: String
  private let isTrusted: @Sendable (LocalSocket) -> Bool
  // Serial, so texts arrive in the order they were dictated; it also keeps the
  // blocking socket calls off the cooperative thread pool.
  private let queue = DispatchQueue(label: "TextInsertion.Inserter", qos: .userInteractive)
  private let logger = Logger(subsystem: "dev.junya.sokki", category: "insert")

  /// Sends text to the installed Sokki input method only.
  public convenience init() {
    self.init(path: InputMethodLink.socketPath) { peer in
      PeerSignature.matches(peer, identifier: InputMethodLink.inputMethodIdentifier)
    }
  }

  init(path: String, isTrusted: @escaping @Sendable (LocalSocket) -> Bool) {
    self.path = path
    self.isTrusted = isTrusted
  }

  /// Returns once the input method has answered, or after a short timeout.
  public func insert(_ text: String) async -> InsertionOutcome {
    if IsSecureEventInputEnabled() { return .blockedBySecureInput }
    return await withCheckedContinuation { continuation in
      queue.async { [self] in continuation.resume(returning: send(text)) }
    }
  }

  private func send(_ text: String) -> InsertionOutcome {
    do {
      let socket = try LocalSocket.connect(to: path)
      defer { socket.close() }
      guard isTrusted(socket) else {
        logger.error("the process on the socket is not Sokki's input method")
        return .inputMethodUnavailable
      }
      socket.setTimeout(seconds: InputMethodLink.timeoutSeconds)
      try socket.send(Data(text.utf8))
      switch try socket.receive().first.flatMap(InsertionReply.init) {
      case .inserted: return .inserted
      case .noTextField: return .noTextField
      case nil: return .inputMethodUnavailable
      }
    } catch {
      logger.error("input method not reachable: \(error)")
      return .inputMethodUnavailable
    }
  }
}
