import CMach
import Foundation
import Security
import Testing

@testable import TextInsertion

struct TextLinkTests {
  private static let shortTimeoutMs: UInt32 = 300

  let service = "dev.junya.sokki.test.\(UUID().uuidString)"

  private static func ownIdentifier() throws -> String {
    var code: SecCode?
    SecCodeCopySelf([], &code)
    var staticCode: SecStaticCode?
    SecCodeCopyStaticCode(try #require(code), [], &staticCode)
    var information: CFDictionary?
    SecCodeCopySigningInformation(try #require(staticCode), [], &information)
    let entries = try #require(information as? [CFString: Any])
    return try #require(entries[kSecCodeInfoIdentifier] as? String)
  }

  /// Answers a greeting like the input method would, then reports any text that follows.
  private static func impersonate(on port: MachPort) throws -> (greeting: Data, text: Data?) {
    let hello = try port.receive(timeoutMs: InputMethodLink.timeoutMs)
    try port.send(.welcome, body: Data(), to: try #require(hello.port), timeoutMs: shortTimeoutMs)
    return (hello.body, try? port.receive(timeoutMs: shortTimeoutMs).body)
  }

  @Test func textArrivesUnchangedAndTheReplyComesBack() async throws {
    let text = String(repeating: "こんにちは、Sokki 👩‍💻\n", count: 5_000)
    try TextReceiver(service: service) { _ in true }.start { received in
      received == text ? .inserted : .noTextField
    }

    let inserter = TextInserter(service: service) { _ in true }
    #expect(await inserter.insert(text) == .inserted)
    #expect(await inserter.insert("other") == .noTextField)
  }

  @Test func processWithTheExpectedSignatureIsAccepted() async throws {
    let identifier = try Self.ownIdentifier()
    let trust: InputMethodLink.Trust = { PeerSignature.matches($0, identifier: identifier) }
    try TextReceiver(service: service, isTrusted: trust).start { _ in .inserted }

    #expect(await TextInserter(service: service, isTrusted: trust).insert("text") == .inserted)
  }

  @Test func processThatCalledExecSinceSendingIsRefused() async throws {
    let identifier = try Self.ownIdentifier()
    let receiver = TextReceiver(service: service) { token in
      // `exec` keeps the process ID and changes its version, the last field of the token.
      var stale = token
      stale.val.7 &+= 1
      return PeerSignature.matches(stale, identifier: identifier)
    }
    try receiver.start { _ in .inserted }

    let outcome = await TextInserter(service: service) { _ in true }.insert("text")
    #expect(outcome == .inputMethodUnavailable)
  }

  @Test func processWithAnotherIdentifierIsRefused() async throws {
    try TextReceiver(service: service, isTrusted: InputMethodLink.trustsApp).start { _ in
      Issue.record("text from an untrusted sender was handled")
      return .inserted
    }

    let outcome = await TextInserter(service: service) { _ in true }.insert("text")
    #expect(outcome == .inputMethodUnavailable)
  }

  @Test func textIsNotSentToAnImpostor() async throws {
    let port = try MachPort(service: service)
    async let seen = Self.impersonate(on: port)

    let outcome = await TextInserter(service: service) { _ in false }.insert("text")
    #expect(outcome == .inputMethodUnavailable)
    #expect(try await seen.greeting.isEmpty)
    #expect(try await seen.text == nil)
  }

  @Test func lateTextIsDropped() throws {
    try TextReceiver(service: service) { _ in true }.start { _ in
      Issue.record("a text was inserted after its deadline")
      return .inserted
    }

    let port = try MachPort()
    let expired = TimedText("text", expiresAfterMs: 0)
    let receiver = try SendRight(service: service)
    try port.send(.text, body: expired.encoded, to: receiver, timeoutMs: Self.shortTimeoutMs)
    #expect(throws: MachFailure.self) { try port.receive(timeoutMs: Self.shortTimeoutMs) }
  }

  @Test func missingInputMethodIsReported() async {
    let outcome = await TextInserter(service: service) { _ in true }.insert("text")
    #expect(outcome == .inputMethodUnavailable)
  }

  @Test func releasedBuildsRequireTheTeam() {
    let released = PeerSignature.requirementText(identifier: "a.b", team: "TEAM")
    #expect(released.contains("identifier \"a.b\""))
    #expect(released.contains("anchor apple generic"))
    #expect(released.contains("certificate leaf[subject.OU] = \"TEAM\""))
    #expect(PeerSignature.requirementText(identifier: "a.b", team: nil) == "identifier \"a.b\"")
  }
}
