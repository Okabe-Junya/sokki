import ApplicationServices
import Carbon.HIToolbox

enum SecureInput {
  /// Looks for the focused element in `target` only, or system-wide when nil.
  static func isActive(in target: pid_t?) -> Bool {
    if IsSecureEventInputEnabled() { return true }
    let root = target.map(AXUIElementCreateApplication) ?? AXUIElementCreateSystemWide()
    return focusedElementIsSecureTextField(under: root)
  }

  private static func focusedElementIsSecureTextField(under root: AXUIElement) -> Bool {
    var focused: CFTypeRef?
    guard
      AXUIElementCopyAttributeValue(root, kAXFocusedUIElementAttribute as CFString, &focused)
        == .success,
      let focused, CFGetTypeID(focused) == AXUIElementGetTypeID()
    else { return false }
    var subrole: CFTypeRef?
    guard
      AXUIElementCopyAttributeValue(
        unsafeDowncast(focused, to: AXUIElement.self), kAXSubroleAttribute as CFString, &subrole)
        == .success
    else { return false }
    return (subrole as? String) == kAXSecureTextFieldSubrole
  }
}
