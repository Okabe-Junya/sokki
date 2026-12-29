import Foundation
import os

/// The input method's end of the link: hands each text sent by Sokki to a handler.
public final class TextReceiver: Sendable {
  /// Inserts one text and says what became of it.
  public typealias Handler = @MainActor @Sendable (String) -> InsertionReply

  private static let retryDelaySeconds = 0.1

  private let service: String
  private let isTrusted: InputMethodLink.Trust
  private let logger = Logger(subsystem: "dev.junya.sokki", category: "receiver")

  /// Accepts text from the Sokki app only.
  public convenience init() {
    self.init(service: InputMethodLink.serviceName, isTrusted: InputMethodLink.trustsApp)
  }

  init(service: String, isTrusted: @escaping InputMethodLink.Trust) {
    self.service = service
    self.isTrusted = isTrusted
  }

  /// Listens on a dedicated thread for the life of the process.
  public func start(handler: @escaping Handler) {
    let claimed = try? MachPort(service: service)
    let thread = Thread { [self] in
      var current = claimed
      while true {
        do {
          // The version being replaced may hold the name until it has quit.
          let port = try current ?? MachPort(service: service)
          current = port
          try answer(try port.receive(), from: port, handler: handler)
        } catch {
          logger.error("message failed: \(String(describing: error), privacy: .public)")
          Thread.sleep(forTimeInterval: Self.retryDelaySeconds)
        }
      }
    }
    thread.name = "TextInsertion.Receiver"
    thread.qualityOfService = .userInteractive
    thread.start()
  }

  private func answer(
    _ message: LinkMessage, from port: MachPort, handler: @escaping Handler
  ) throws {
    guard isTrusted(message.sender) else {
      logger.error("refused a message that is not from Sokki")
      return
    }
    guard let sender = message.port else { return }
    switch message.kind {
    case .hello:
      try port.send(.welcome, body: Data(), to: sender, timeoutMs: 0)
    case .text:
      guard let text = TimedText(encoded: message.body) else { return }
      let reply = DispatchQueue.main.sync {
        MainActor.assumeIsolated { text.isExpired ? nil : handler(text.text) }
      }
      guard let reply else {
        logger.error("dropped a text that arrived too late")
        return
      }
      try port.send(.answer, body: Data([reply.rawValue]), to: sender, timeoutMs: 0)
    case .welcome, .answer, nil:
      break
    }
  }
}
