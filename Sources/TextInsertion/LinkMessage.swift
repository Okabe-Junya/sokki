import Foundation

/// A received message, with the sender as recorded by the kernel.
struct LinkMessage: Sendable {
  /// The steps of one insertion, in order (ADR 17).
  enum Kind: Int32 {
    /// Sokki asks for the port that takes text.
    case hello = 1
    /// The input method hands over that port.
    case welcome = 2
    /// Sokki sends a deadline and the text.
    case text = 3
    /// The input method answers with an `InsertionReply`.
    case answer = 4
  }

  let kind: Kind?
  let body: Data
  let sender: audit_token_t
  /// The port the sender attached, if any.
  let port: SendRight?
}
