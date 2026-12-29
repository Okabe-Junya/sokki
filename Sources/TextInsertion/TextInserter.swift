import Carbon.HIToolbox
import os

/// Inserts text into the focused text field through Sokki's input method (ADR 17).
public final class TextInserter: Sendable {
  private let service: String
  private let isTrusted: InputMethodLink.Trust
  private let isSecureInputActive: @Sendable () -> Bool
  // Serial, so texts arrive in the order they were dictated; it also keeps the
  // blocking calls off the cooperative thread pool.
  private let queue = DispatchQueue(label: "TextInsertion.Inserter", qos: .userInteractive)
  private let logger = Logger(subsystem: "dev.junya.sokki", category: "insert")

  /// Sends text to the installed Sokki input method only.
  public convenience init() {
    self.init(
      service: InputMethodLink.serviceName,
      isSecureInputActive: { IsSecureEventInputEnabled() },
      isTrusted: InputMethodLink.trustsInputMethod)
  }

  init(
    service: String,
    isSecureInputActive: @escaping @Sendable () -> Bool,
    isTrusted: @escaping InputMethodLink.Trust
  ) {
    self.service = service
    self.isSecureInputActive = isSecureInputActive
    self.isTrusted = isTrusted
  }

  /// Returns once the input method has answered, or after a short timeout.
  public func insert(_ text: String) async -> InsertionOutcome {
    if isSecureInputActive() { return .blockedBySecureInput }
    return await withCheckedContinuation { continuation in
      queue.async { [self] in continuation.resume(returning: send(text)) }
    }
  }

  private func send(_ text: String) -> InsertionOutcome {
    do {
      let port = try MachPort()
      let timeout = InputMethodLink.timeoutMs
      // Any process can claim the service name, so it only gets a greeting. The text goes to
      // the port in the reply, which the kernel vouches came from the input method.
      try port.send(.hello, body: Data(), to: try SendRight(service: service), timeoutMs: timeout)
      let welcome = try port.receive(timeoutMs: timeout)
      guard isTrusted(welcome.sender), welcome.kind == .welcome, let receiver = welcome.port else {
        logger.error("the process behind the service name is not Sokki's input method")
        return .inputMethodUnavailable
      }
      let timed = TimedText(text, expiresAfterMs: timeout)
      try port.send(.text, body: timed.encoded, to: receiver, timeoutMs: timeout)
      let answer = try port.receive(timeoutMs: timeout)
      guard isTrusted(answer.sender), answer.kind == .answer else {
        return .inputMethodUnavailable
      }
      switch answer.body.first.flatMap(InsertionReply.init) {
      case .inserted: return .inserted
      case .noTextField: return .noTextField
      case .blockedBySecureInput: return .blockedBySecureInput
      case nil: return .inputMethodUnavailable
      }
    } catch {
      logger.error("input method not reachable: \(String(describing: error), privacy: .public)")
      return .inputMethodUnavailable
    }
  }
}
