import Carbon.HIToolbox
import InputMethodKit
import TextInsertion
import os

/// One text input session; macOS activates the one whose text field has focus.
@objc(InputController)
final class InputController: IMKInputController {
  // InputMethodKit calls controllers on the main thread, but its headers do not say so to
  // the compiler. A palette can see the next field activate before the last one deactivates.
  private static let active = OSAllocatedUnfairLock<InputController?>(uncheckedState: nil)

  @MainActor
  static func insert(_ text: String) -> InsertionReply {
    // The user may have moved to a password field since Sokki checked.
    if IsSecureEventInputEnabled() { return .blockedBySecureInput }
    guard let client = active.withLockUnchecked({ $0 })?.client() else { return .noTextField }
    client.insertText(
      text, replacementRange: NSRange(location: NSNotFound, length: NSNotFound))
    return .inserted
  }

  override func activateServer(_ sender: Any?) {
    super.activateServer(sender)
    Self.active.withLockUnchecked { $0 = self }
  }

  override func deactivateServer(_ sender: Any?) {
    resign()
    super.deactivateServer(sender)
  }

  override func inputControllerWillClose() {
    resign()
    super.inputControllerWillClose()
  }

  private func resign() {
    Self.active.withLockUnchecked { active in
      if active === self { active = nil }
    }
  }
}
