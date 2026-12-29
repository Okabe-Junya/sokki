import Foundation
import Security

/// Identifies the process that sent a message by its code signature (ADR 17).
enum PeerSignature {
  /// Whether the sender is signed as `identifier` by the team that signed this process.
  static func matches(_ token: audit_token_t, identifier: String) -> Bool {
    do {
      let team = try ownTeamIdentifier()
      guard let peer = code(of: token),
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

  // The token names one process instance, so neither a reused process ID nor a process that
  // has called `exec` since sending resolves to the sender.
  private static func code(of token: audit_token_t) -> SecCode? {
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
    // The team is read from the file on disk, which must still be the one running.
    try check(SecCodeCheckValidity(code, [], nil))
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
