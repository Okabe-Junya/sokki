import CMach

/// The right to send messages to one Mach port, released with the object.
final class SendRight: Sendable {
  let name: mach_port_t

  /// Takes over a right this process already holds.
  init(owning name: mach_port_t) {
    self.name = name
  }

  convenience init(service: String) throws {
    var found = mach_port_t()
    try MachFailure.check(cmach_look_up(service, &found))
    self.init(owning: found)
  }

  deinit {
    mach_port_deallocate(cmach_task(), name)
  }
}
