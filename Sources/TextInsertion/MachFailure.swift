import Darwin

/// A failed Mach call.
struct MachFailure: Error {
  let code: kern_return_t

  static func check(_ code: kern_return_t) throws {
    guard code == KERN_SUCCESS else { throw Self(code: code) }
  }
}
