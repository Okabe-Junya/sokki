import Foundation

/// A blocking Unix domain stream socket that carries length-prefixed messages.
struct LocalSocket: Sendable {
  private static let maximumMessageBytes = 1_048_576
  private static let backlog: Int32 = 4

  let descriptor: Int32

  static func listen(at path: String) throws -> Self {
    let socket = try make()
    do {
      // A previous process may have left its socket file behind.
      unlink(path)
      try socket.withAddress(path) { try check(Darwin.bind(socket.descriptor, $0, $1)) }
      try check(Darwin.listen(socket.descriptor, backlog))
      return socket
    } catch {
      socket.close()
      throw error
    }
  }

  static func connect(to path: String) throws -> Self {
    let socket = try make()
    do {
      try socket.withAddress(path) { try check(Darwin.connect(socket.descriptor, $0, $1)) }
      return socket
    } catch {
      socket.close()
      throw error
    }
  }

  private static func make() throws -> Self {
    let created = Darwin.socket(AF_UNIX, SOCK_STREAM, 0)
    try check(created)
    let socket = Self(descriptor: created)
    socket.setOption(SO_NOSIGPIPE, to: Int32(1))
    return socket
  }

  private static func check(_ result: Int32) throws {
    guard result >= 0 else { throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO) }
  }

  func accept() throws -> Self {
    let accepted = Darwin.accept(descriptor, nil, nil)
    try Self.check(accepted)
    let socket = Self(descriptor: accepted)
    socket.setOption(SO_NOSIGPIPE, to: Int32(1))
    return socket
  }

  func close() {
    Darwin.close(descriptor)
  }

  func setTimeout(seconds: Int) {
    let timeout = timeval(tv_sec: seconds, tv_usec: 0)
    setOption(SO_RCVTIMEO, to: timeout)
    setOption(SO_SNDTIMEO, to: timeout)
  }

  func send(_ message: Data) throws {
    var frame = withUnsafeBytes(of: UInt32(message.count).bigEndian) { Data($0) }
    frame.append(message)
    var sent = 0
    while sent < frame.count {
      let count = frame.withUnsafeBytes { bytes in
        Darwin.write(descriptor, bytes.baseAddress?.advanced(by: sent), bytes.count - sent)
      }
      guard count > 0 else { throw POSIXError(.EPIPE) }
      sent += count
    }
  }

  func receive() throws -> Data {
    let header = try read(MemoryLayout<UInt32>.size)
    let length = header.reduce(0) { $0 << UInt8.bitWidth | Int($1) }
    guard length <= Self.maximumMessageBytes else { throw POSIXError(.EMSGSIZE) }
    return try read(length)
  }

  private func read(_ length: Int) throws -> Data {
    var data = Data(count: length)
    var received = 0
    while received < length {
      let count = data.withUnsafeMutableBytes { bytes in
        Darwin.read(descriptor, bytes.baseAddress?.advanced(by: received), length - received)
      }
      guard count > 0 else { throw POSIXError(.ECONNRESET) }
      received += count
    }
    return data
  }

  private func setOption<Value>(_ option: Int32, to value: Value) {
    withUnsafeBytes(of: value) { bytes in
      _ = setsockopt(
        descriptor, SOL_SOCKET, option, bytes.baseAddress, socklen_t(bytes.count))
    }
  }

  private func withAddress(
    _ path: String, _ body: (UnsafePointer<sockaddr>, socklen_t) throws -> Void
  ) throws {
    var address = sockaddr_un()
    address.sun_family = sa_family_t(AF_UNIX)
    let fits = withUnsafeMutableBytes(of: &address.sun_path) { buffer in
      // One byte stays zero to terminate the path.
      guard path.utf8.count < buffer.count else { return false }
      buffer.copyBytes(from: path.utf8)
      return true
    }
    guard fits else { throw POSIXError(.ENAMETOOLONG) }
    try withUnsafePointer(to: address) { pointer in
      try pointer.withMemoryRebound(to: sockaddr.self, capacity: 1) { generic in
        try body(generic, socklen_t(MemoryLayout<sockaddr_un>.size))
      }
    }
  }
}
