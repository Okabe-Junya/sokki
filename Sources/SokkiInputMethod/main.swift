import AppKit
import InputMethodKit
import TextInsertion

let connection = Bundle.main.object(forInfoDictionaryKey: "InputMethodConnectionName") as? String
let server = IMKServer(name: connection, bundleIdentifier: Bundle.main.bundleIdentifier)

do {
  try TextReceiver().start(handler: InputController.insert)
} catch {
  fatalError("cannot listen for Sokki: \(error)")
}
withExtendedLifetime(server) { NSApplication.shared.run() }
