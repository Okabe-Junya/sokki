import Foundation
import Testing

@testable import TextInsertion

struct TextLinkTests {
  // Socket paths are limited to 103 bytes, which the test bundle's own directories exceed.
  let path = "/tmp/sokki-\(UUID().uuidString.prefix(8))/link.sock"

  @Test func textArrivesUnchangedAndTheReplyComesBack() async throws {
    let text = String(repeating: "こんにちは、Sokki 👩‍💻\n", count: 5_000)
    let receiver = TextReceiver(path: path) { _ in true }
    try receiver.start { $0 == text ? .inserted : .noTextField }

    #expect(await TextInserter(path: path) { _ in true }.insert(text) == .inserted)
    #expect(await TextInserter(path: path) { _ in true }.insert("other") == .noTextField)
  }

  @Test func untrustedSenderIsRefusedBeforeItsTextIsHandled() async throws {
    let receiver = TextReceiver(path: path) { _ in false }
    try receiver.start { _ in
      Issue.record("text from an untrusted sender was handled")
      return .inserted
    }

    let outcome = await TextInserter(path: path) { _ in true }.insert("text")
    #expect(outcome == .inputMethodUnavailable)
  }

  @Test func textIsNotSentToAnUntrustedReceiver() async throws {
    let receiver = TextReceiver(path: path) { _ in true }
    try receiver.start { _ in
      Issue.record("text reached an untrusted receiver")
      return .inserted
    }

    let outcome = await TextInserter(path: path) { _ in false }.insert("text")
    #expect(outcome == .inputMethodUnavailable)
  }

  @Test func missingInputMethodIsReported() async {
    let outcome = await TextInserter(path: path) { _ in true }.insert("text")
    #expect(outcome == .inputMethodUnavailable)
  }

  @Test func processWithAnotherIdentifierIsNotSokki() async throws {
    let receiver = TextReceiver(path: path) { peer in
      PeerSignature.matches(peer, identifier: InputMethodLink.appIdentifier)
    }
    try receiver.start { _ in .inserted }

    let outcome = await TextInserter(path: path) { _ in true }.insert("text")
    #expect(outcome == .inputMethodUnavailable)
  }

  @Test func onlyTheUserCanOpenTheSocketDirectory() throws {
    try TextReceiver(path: path) { _ in true }.start { _ in .inserted }

    let directory = URL(filePath: path).deletingLastPathComponent().path
    let attributes = try FileManager.default.attributesOfItem(atPath: directory)
    #expect(attributes[.posixPermissions] as? Int == 0o700)
  }

  @Test func releasedBuildsRequireTheTeam() {
    let released = PeerSignature.requirementText(identifier: "a.b", team: "TEAM")
    #expect(released.contains("identifier \"a.b\""))
    #expect(released.contains("anchor apple generic"))
    #expect(released.contains("certificate leaf[subject.OU] = \"TEAM\""))
    #expect(PeerSignature.requirementText(identifier: "a.b", team: nil) == "identifier \"a.b\"")
  }
}
