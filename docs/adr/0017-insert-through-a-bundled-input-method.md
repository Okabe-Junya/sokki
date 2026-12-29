# ADR 17: Insert Text Through a Bundled Input Method

Date: 2026-12-30

## Status

Accepted

Supersedes ADR 5.

## Context

ADR 5 inserts by pressing ⌘V in the frontmost app, which counts as controlling that app. Since macOS 27.3 this needs System & App Protection Override: either the user lists every app to dictate into, or accepts a warning that Sokki can read all messages, photos, and browsing data. Neither fits an app that only types text. Pasting also has to borrow the clipboard and give it back.

macOS has a path made for typing: an input method hands text to the focused text field through InputMethodKit. A palette input method, the type Apple's own dictation uses, stays active next to the selected keyboard, so the user's Japanese input method does not have to be switched. A prototype on macOS 27.4 inserted text into a terminal and into Chrome in under 10 ms, with no access to other apps and nothing added to a list (#71).

An input method has to be a separate bundle in `~/Library/Input Methods` and is launched by the system, not by Sokki. Making Sokki itself that bundle would move the app out of `/Applications` and tie the menu bar app's lifetime to the text input system. A separate bundle needs a channel from Sokki, and a channel that types any text it receives would let another process type into the user's apps.

## Decision

We will ship a small palette input method inside `Sokki.app`. Sokki copies it to `~/Library/Input Methods`, registers it, asks the system to enable it, and replaces it when the bundled version differs. It does nothing but insert text it receives from Sokki into the focused text field: it handles no key events, keeps no text, and writes none to a log.

Sokki and the input method exchange Mach messages. The kernel attaches the sender's audit token to every message, and each side checks the code signature behind it: the expected bundle identifier and the same Team ID. The input method first hands Sokki a port that only it can read, and Sokki sends the transcript there, never to whichever process answers to the service name. Builds without a Team ID, which are never released, check the identifier only. Each text carries a deadline, so one that Sokki has reported as not inserted is not typed later.

We do not use a Unix domain socket: its audit token names the last process that used the socket, so another process can read or send text and then turn into the genuine program with `exec` before the check. XPC checks every message too, but its named services need a launchd job, which an input method started by the system does not have.

Nothing is inserted while secure input is active. Sokki no longer posts key events, reads other apps' interface elements, or writes to the clipboard to insert text, and does not ask for System & App Protection Override. There is no fallback to pasting.

ADR 13 stays in force. Its "no app read the pasteboard" case becomes: the input method is not enabled or does not answer, or no text field has focus.

## Consequences

Positive: dictation works in every app that accepts an input method, without the strongest permission macOS has; the clipboard is never touched unless the user copies a transcript; insertion no longer waits for held modifiers or for a read receipt.

Negative: the user has to enable the input method once; apps that take raw key events instead of text input, such as some remote desktops and games, cannot be dictated into; the input method API reports no receipt, so a field that ignores the text looks inserted; there is a second bundle to sign, notarize, install, and update, and it stays in `~/Library/Input Methods` when the user deletes Sokki.

Neutral: the message port is internal and accepts only Sokki, so ADR 10's rule against an automation surface still holds; the hotkey keeps its event tap and Input Monitoring permission (ADR 12).
