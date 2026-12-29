import CMach
import Foundation

/// A Mach port that only this process can read.
///
/// The kernel attaches the sender's audit token to each message, and the right to read a
/// port does not survive `exec`, so neither end can be swapped for another program.
final class MachPort: Sendable {
  private static let maximumBodyBytes = 1_048_576
  private static let headerBytes = MemoryLayout<mach_msg_header_t>.size
  private static let lengthBytes = MemoryLayout<UInt32>.size
  private static let bodyOffset = headerBytes + lengthBytes
  private static let nullPort = mach_port_t(MACH_PORT_NULL)

  private let name: mach_port_t

  // Mach messages are padded to four bytes.
  private static func padded(_ count: Int) -> Int {
    (count + lengthBytes - 1) / lengthBytes * lengthBytes
  }

  private static func body(in buffer: UnsafeRawBufferPointer, messageSize: Int) throws -> Data {
    guard messageSize >= bodyOffset else { throw MachFailure(code: MACH_RCV_INVALID_DATA) }
    let length = Int(buffer.load(fromByteOffset: headerBytes, as: UInt32.self))
    guard length <= messageSize - bodyOffset else {
      throw MachFailure(code: MACH_RCV_INVALID_DATA)
    }
    return Data(buffer[bodyOffset..<bodyOffset + length])
  }

  init() throws {
    var created = mach_port_t()
    try MachFailure.check(mach_port_allocate(cmach_task(), MACH_PORT_RIGHT_RECEIVE, &created))
    name = created
  }

  /// Creates a port that other processes of this login session can look up.
  init(service: String) throws {
    var created = mach_port_t()
    try MachFailure.check(cmach_check_in(service, &created))
    name = created
  }

  deinit {
    mach_port_mod_refs(cmach_task(), name, MACH_PORT_RIGHT_RECEIVE, -1)
  }

  /// Sends a message that carries the right to send back to this port.
  func send(
    _ kind: LinkMessage.Kind, body: Data, to destination: SendRight, timeoutMs: UInt32
  ) throws {
    guard body.count <= Self.maximumBodyBytes else {
      throw MachFailure(code: MACH_SEND_TOO_LARGE)
    }
    let size = Self.padded(Self.bodyOffset + body.count)
    var header = mach_msg_header_t()
    header.msgh_bits = cmach_bits(
      mach_msg_bits_t(MACH_MSG_TYPE_COPY_SEND), mach_msg_bits_t(MACH_MSG_TYPE_MAKE_SEND))
    header.msgh_size = mach_msg_size_t(size)
    header.msgh_remote_port = destination.name
    header.msgh_local_port = name
    header.msgh_id = kind.rawValue
    var message = Data(count: size)
    try message.withUnsafeMutableBytes { bytes in
      bytes.storeBytes(of: header, as: mach_msg_header_t.self)
      bytes.storeBytes(of: UInt32(body.count), toByteOffset: Self.headerBytes, as: UInt32.self)
      UnsafeMutableRawBufferPointer(rebasing: bytes[Self.bodyOffset...]).copyBytes(from: body)
      let pointer = bytes.assumingMemoryBound(to: mach_msg_header_t.self).baseAddress
      let options = MACH_SEND_MSG | MACH_SEND_TIMEOUT
      try MachFailure.check(
        mach_msg(pointer, options, header.msgh_size, 0, Self.nullPort, timeoutMs, Self.nullPort))
    }
  }

  /// Waits for the next message, forever without a timeout.
  func receive(timeoutMs: UInt32? = nil) throws -> LinkMessage {
    let capacity =
      Self.padded(Self.bodyOffset + Self.maximumBodyBytes)
      + MemoryLayout<mach_msg_audit_trailer_t>.size
    let buffer = UnsafeMutableRawBufferPointer.allocate(
      byteCount: capacity, alignment: MemoryLayout<mach_msg_header_t>.alignment)
    defer { buffer.deallocate() }
    let pointer = buffer.assumingMemoryBound(to: mach_msg_header_t.self).baseAddress
    let limit = mach_msg_size_t(capacity)
    let options =
      MACH_RCV_MSG | cmach_audit_trailer() | (timeoutMs == nil ? 0 : MACH_RCV_TIMEOUT)
    try MachFailure.check(
      mach_msg(pointer, options, 0, limit, name, timeoutMs ?? 0, Self.nullPort))
    let header = buffer.load(as: mach_msg_header_t.self)
    // Only simple messages belong to the protocol; others could carry rights and memory.
    guard !cmach_is_complex(header.msgh_bits) else {
      mach_msg_destroy(pointer)
      throw MachFailure(code: MACH_RCV_INVALID_DATA)
    }
    let remote = header.msgh_remote_port
    let port = remote == Self.nullPort ? nil : SendRight(owning: remote)
    let size = Int(header.msgh_size)
    let trailer = buffer.loadUnaligned(
      fromByteOffset: Self.padded(size), as: mach_msg_audit_trailer_t.self)
    return LinkMessage(
      kind: LinkMessage.Kind(rawValue: header.msgh_id),
      body: try Self.body(in: UnsafeRawBufferPointer(buffer), messageSize: size),
      sender: trailer.msgh_audit,
      port: port)
  }
}
