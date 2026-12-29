import Foundation
import Security

/// Identifies the process at the other end of a socket by its code signature (ADR 17).
enum PeerSignature {
  /// Whether the peer is signed as `identifier` by the team that signed this process.
  static func matches(_ socket: LocalSocket, identifier: String) -> Bool {
    do {
      let team = try ownTeamIdentifier()
      guard let peer = code(of: socket),
        let expected = requirement(identifier: identifier, team: team)
      else { return false }
      return SecCodeCheckValidity(peer, [], expected) == errSecSuccess
    } catch {
      return false
    }
  }

  /// Builds without a team are never released, so they are matched by identifier alone.
  static func requirementText(identifier: String, team: String?) -> String {
    let base = "identifier \"\(identifier)\""
    guard let team else { return base }
    return base + " and anchor apple generic and certificate leaf[subject.OU] = \"\(team)\""
  }

  private static func requirement(identifier: String, team: String?) -> SecRequirement? {
    var requirement: SecRequirement?
    let text = requirementText(identifier: identifier, team: team)
    SecRequirementCreateWithString(text as CFString, [], &requirement)
    return requirement
  }

  // The audit token names one process instance, so a reused process ID cannot pass.
  private static func code(of socket: LocalSocket) -> SecCode? {
    var token = audit_token_t()
    var size = socklen_t(MemoryLayout<audit_token_t>.size)
    guard getsockopt(socket.descriptor, SOL_LOCAL, LOCAL_PEERTOKEN, &token, &size) == 0 else {
      return nil
    }
    let attributes = [kSecGuestAttributeAudit: withUnsafeBytes(of: token) { Data($0) }]
    var code: SecCode?
    SecCodeCopyGuestWithAttributes(nil, attributes as CFDictionary, [], &code)
    return code
  }

  // A failed lookup throws instead of reading as "no team", which would weaken the check.
  private static func ownTeamIdentifier() throws -> String? {
    var code: SecCode?
    try check(SecCodeCopySelf([], &code))
    var staticCode: SecStaticCode?
    var information: CFDictionary?
    guard let code else { throw POSIXError(.EAUTH) }
    try check(SecCodeCopyStaticCode(code, [], &staticCode))
    guard let staticCode else { throw POSIXError(.EAUTH) }
    let flags = SecCSFlags(rawValue: kSecCSSigningInformation)
    try check(SecCodeCopySigningInformation(staticCode, flags, &information))
    guard let entries = information as? [CFString: Any] else { throw POSIXError(.EAUTH) }
    return entries[kSecCodeInfoTeamIdentifier] as? String
  }

  private static func check(_ status: OSStatus) throws {
    guard status == errSecSuccess else {
      throw NSError(domain: NSOSStatusErrorDomain, code: Int(status))
    }
  }
}
