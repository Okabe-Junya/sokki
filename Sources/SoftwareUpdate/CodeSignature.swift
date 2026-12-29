import Foundation
import Security

/// Code-signing checks on top of the Security framework.
enum CodeSignature {
  // Apple's documented requirement for a Developer ID signature: the
  // intermediate and leaf certificates carry these extensions. Notarization is
  // required as well, as Gatekeeper would for a quarantined download.
  private static let developerID =
    "anchor apple generic and certificate 1[field.1.2.840.113635.100.6.2.6] exists "
    + "and certificate leaf[field.1.2.840.113635.100.6.1.13] exists and notarized"

  /// The Team ID the running app is signed with; `nil` for ad-hoc and self-signed builds.
  static func teamOfRunningApp() -> String? {
    var code: SecCode?
    var staticCode: SecStaticCode?
    var information: CFDictionary?
    guard SecCodeCopySelf([], &code) == errSecSuccess, let code,
      SecCodeCopyStaticCode(code, [], &staticCode) == errSecSuccess, let staticCode,
      SecCodeCopySigningInformation(
        staticCode, SecCSFlags(rawValue: kSecCSSigningInformation), &information) == errSecSuccess,
      let values = information as? [String: Any]
    else { return nil }
    return values[kSecCodeInfoTeamIdentifier as String] as? String
  }

  /// A requirement met only by code signed with `team`'s Developer ID certificate
  /// and, when given, carrying `identifier`.
  static func requirement(team: String, identifier: String? = nil) -> String {
    let signedByTeam = "\(developerID) and certificate leaf[subject.OU] = \"\(team)\""
    guard let identifier else { return signedByTeam }
    return "\(signedByTeam) and identifier \"\(identifier)\""
  }

  /// Throws unless `item`, an app bundle or a disk image, has an intact signature
  /// that meets `requirement`.
  static func verify(_ item: URL, meets requirement: String) throws {
    var code: SecStaticCode?
    var parsed: SecRequirement?
    let flags = SecCSFlags(
      rawValue: kSecCSCheckAllArchitectures | kSecCSStrictValidate | kSecCSCheckNestedCode)
    guard SecStaticCodeCreateWithPath(item as CFURL, [], &code) == errSecSuccess, let code,
      SecRequirementCreateWithString(requirement as CFString, [], &parsed) == errSecSuccess,
      let parsed,
      SecStaticCodeCheckValidity(code, flags, parsed) == errSecSuccess
    else { throw UpdateInstallError.signature(item.lastPathComponent) }
  }
}
