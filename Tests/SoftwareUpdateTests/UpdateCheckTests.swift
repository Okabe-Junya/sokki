import Foundation
import Testing

@testable import SoftwareUpdate

struct UpdateCheckTests {
  private static let release = #"{"tag_name": "v0.5.0", "assets": [{"name": "Sokki.dmg"}]}"#

  private static func checker(body: String, status: Int = 200) -> UpdateChecker {
    UpdateChecker { request in
      let response = HTTPURLResponse(
        url: try #require(request.url), statusCode: status, httpVersion: nil, headerFields: nil)
      return (Data(body.utf8), try #require(response))
    }
  }

  @Test(arguments: ["0.4.1", "v0.4.1"])
  func parsesAReleaseVersion(_ string: String) throws {
    #expect(try #require(Version(string)).description == "0.4.1")
  }

  @Test(arguments: ["", "dev", "0.4", "0.4.1.2", "0.4.1-3-gc57a646", "0.4.x", "-1.0.0"])
  func rejectsAnythingElse(_ string: String) {
    #expect(Version(string) == nil)
  }

  @Test func comparesNumerically() throws {
    #expect(try #require(Version("0.9.0")) < #require(Version("0.10.0")))
    #expect(try #require(Version("0.4.9")) < #require(Version("1.0.0")))
    #expect(try #require(Version("v0.4.1")) == #require(Version("0.4.1")))
  }

  @Test func reportsANewerRelease() async throws {
    let latest = try #require(Version("0.5.0"))
    let status = try await Self.checker(body: Self.release)
      .check(current: #require(Version("0.4.1")))
    #expect(status == .available(latest))
  }

  @Test(arguments: ["0.5.0", "0.6.0"])
  func isUpToDateAtOrPastTheLatestRelease(_ current: String) async throws {
    let status = try await Self.checker(body: Self.release)
      .check(current: #require(Version(current)))
    #expect(status == .upToDate)
  }

  @Test func ignoresAReleaseWithoutADiskImage() async throws {
    let body = #"{"tag_name": "v0.5.0", "assets": [{"name": "Sokki.dmg.sha256"}]}"#
    let status = try await Self.checker(body: body).check(current: #require(Version("0.4.1")))
    #expect(status == .upToDate)
  }

  @Test func asksGitHubWithoutTheDefaultHeaders() async throws {
    let checker = UpdateChecker { request in
      #expect(request.url?.host() == "api.github.com")
      #expect(request.value(forHTTPHeaderField: "User-Agent") == "Sokki")
      #expect(request.value(forHTTPHeaderField: "Accept-Language") == "en")
      throw CancellationError()
    }
    await #expect(throws: CancellationError.self) {
      try await checker.check(current: #require(Version("0.4.1")))
    }
  }

  @Test func failsOnAnErrorStatus() async throws {
    let checker = Self.checker(body: #"{"message": "rate limit exceeded"}"#, status: 403)
    await #expect(throws: UpdateCheckError.unexpectedStatus(403)) {
      try await checker.check(current: #require(Version("0.4.1")))
    }
  }

  @Test func failsOnATagThatIsNotAVersion() async throws {
    let checker = Self.checker(body: #"{"tag_name": "nightly", "assets": []}"#)
    await #expect(throws: UpdateCheckError.unreadableTag("nightly")) {
      try await checker.check(current: #require(Version("0.4.1")))
    }
  }
}
