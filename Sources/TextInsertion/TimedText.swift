import Foundation

/// A text that must not be inserted after its deadline.
struct TimedText {
  private static let deadlineBytes = MemoryLayout<UInt64>.size

  let text: String
  /// In `DispatchTime` uptime, which all processes share.
  let deadline: UInt64

  var isExpired: Bool { DispatchTime.now().uptimeNanoseconds >= deadline }

  var encoded: Data {
    withUnsafeBytes(of: deadline) { Data($0) } + Data(text.utf8)
  }

  init(_ text: String, expiresAfterMs milliseconds: UInt32) {
    self.text = text
    deadline = (DispatchTime.now() + .milliseconds(Int(milliseconds))).uptimeNanoseconds
  }

  init?(encoded: Data) {
    guard encoded.count >= Self.deadlineBytes,
      let decoded = String(bytes: encoded.dropFirst(Self.deadlineBytes), encoding: .utf8)
    else { return nil }
    text = decoded
    deadline = encoded.withUnsafeBytes { $0.loadUnaligned(as: UInt64.self) }
  }
}
