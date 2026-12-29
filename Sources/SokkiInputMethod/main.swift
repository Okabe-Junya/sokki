import AppKit
import InputMethodKit
import TextInsertion

let connection = Bundle.main.object(forInfoDictionaryKey: "InputMethodConnectionName") as? String
let server = IMKServer(name: connection, bundleIdentifier: Bundle.main.bundleIdentifier)

TextReceiver().start(handler: InputController.insert)
withExtendedLifetime(server) { NSApplication.shared.run() }
