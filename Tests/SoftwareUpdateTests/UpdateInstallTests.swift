import Foundation
import Testing

@testable import SoftwareUpdate

struct UpdateInstallTests {
  private static let calculator = URL(filePath: "/System/Applications/Calculator.app")

  private static func temporaryDirectory() throws -> URL {
    let directory = FileManager.default.temporaryDirectory
      .appending(path: "sokki-\(UUID().uuidString)")
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    return directory
  }

  @Test func acceptsASignatureThatMeetsTheRequirement() throws {
    try CodeSignature.verify(Self.calculator, meets: "anchor apple")
  }

  @Test func rejectsCodeSignedBySomeoneElse() {
    let requirement = CodeSignature.requirement(team: "ABCDE12345")
    #expect(throws: UpdateInstallError.signature("Calculator.app")) {
      try CodeSignature.verify(Self.calculator, meets: requirement)
    }
  }

  @Test func rejectsAnotherIdentifier() {
    #expect(throws: UpdateInstallError.signature("Calculator.app")) {
      try CodeSignature.verify(
        Self.calculator, meets: #"anchor apple and identifier "dev.junya.sokki""#)
    }
  }

  @Test func rejectsUnsignedFiles() throws {
    let file = try Self.temporaryDirectory().appending(path: "Sokki.dmg")
    try Data("not a disk image".utf8).write(to: file)
    #expect(throws: UpdateInstallError.signature("Sokki.dmg")) {
      try CodeSignature.verify(file, meets: "anchor apple")
    }
  }

  @Test func requirementNamesTheTeamAndTheIdentifier() {
    let requirement = CodeSignature.requirement(team: "ABCDE12345", identifier: "dev.junya.sokki")
    #expect(requirement.contains(#"certificate leaf[subject.OU] = "ABCDE12345""#))
    #expect(requirement.hasSuffix(#"and identifier "dev.junya.sokki""#))
  }

  @Test func downloadsTheImageOfTheOfferedVersion() throws {
    let url = UpdateInstaller.imageURL(for: try #require(Version("0.5.0")))
    #expect(
      url.absoluteString
        == "https://github.com/Okabe-Junya/sokki/releases/download/v0.5.0/Sokki.dmg")
  }

  @Test func mountsAnImageWhileTheBodyRunsAndDetachesAfter() throws {
    let directory = try Self.temporaryDirectory()
    defer { try? FileManager.default.removeItem(at: directory) }
    let source = directory.appending(path: "source")
    let image = directory.appending(path: "test.dmg")
    let mountPoint = directory.appending(path: "mount")
    try FileManager.default.createDirectory(at: source, withIntermediateDirectories: false)
    try FileManager.default.createDirectory(at: mountPoint, withIntermediateDirectories: false)
    try Data("hello".utf8).write(to: source.appending(path: "note.txt"))
    try DiskImage.hdiutil(["create", "-srcfolder", source.path, "-format", "UDZO", image.path])

    let note = mountPoint.appending(path: "note.txt")
    let text = try DiskImage.withMounted(image, at: mountPoint) { volume in
      try String(contentsOf: volume.appending(path: "note.txt"), encoding: .utf8)
    }
    #expect(text == "hello")
    #expect(!FileManager.default.fileExists(atPath: note.path))
  }

  @Test func reportsAnImageThatCannotBeMounted() throws {
    let directory = try Self.temporaryDirectory()
    defer { try? FileManager.default.removeItem(at: directory) }
    #expect(throws: UpdateInstallError.self) {
      try DiskImage.withMounted(directory.appending(path: "missing.dmg"), at: directory) { $0 }
    }
  }
}
