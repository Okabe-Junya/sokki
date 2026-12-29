import Foundation
import os

/// The input method's end of the link: hands each text sent by Sokki to a handler.
public final class TextReceiver: Sendable {
  public typealias Handler = @MainActor @Sendable (String) -> InsertionReply

  private static let ownerOnly = 0o700

  private let path: String
  private let isTrusted: @Sendable (LocalSocket) -> Bool
  private let logger = Logger(subsystem: "dev.junya.sokki", category: "receiver")

  /// Accepts text from the Sokki app only.
  public convenience init() {
    self.init(path: InputMethodLink.socketPath) { peer in
      PeerSignature.matches(peer, identifier: InputMethodLink.appIdentifier)
    }
  }

  init(path: String, isTrusted: @escaping @Sendable (LocalSocket) -> Bool) {
    self.path = path
    self.isTrusted = isTrusted
  }

  /// Listens on a dedicated thread for the life of the process.
  public func start(handler: @escaping Handler) throws {
    let directory = URL(filePath: path).deletingLastPathComponent().path
    let attributes: [FileAttributeKey: Any] = [.posixPermissions: Self.ownerOnly]
    try FileManager.default.createDirectory(
      atPath: directory, withIntermediateDirectories: true, attributes: attributes)
    try FileManager.default.setAttributes(attributes, ofItemAtPath: directory)
    let listener = try LocalSocket.listen(at: path)
    let thread = Thread { [self] in
      while true {
        do {
          let peer = try listener.accept()
          defer { peer.close() }
          try serve(peer, handler: handler)
        } catch {
          logger.error("connection failed: \(error)")
        }
      }
    }
    thread.name = "TextInsertion.Receiver"
    thread.qualityOfService = .userInteractive
    thread.start()
  }

  private func serve(_ peer: LocalSocket, handler: @escaping Handler) throws {
    guard isTrusted(peer) else {
      logger.error("refused a connection that is not from Sokki")
      return
    }
    peer.setTimeout(seconds: InputMethodLink.timeoutSeconds)
    guard let text = String(bytes: try peer.receive(), encoding: .utf8) else {
      throw POSIXError(.EILSEQ)
    }
    let reply = DispatchQueue.main.sync { MainActor.assumeIsolated { handler(text) } }
    try peer.send(Data([reply.rawValue]))
  }
}
