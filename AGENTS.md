# AGENTS.md

Working agreement for AI agents in this repository.

- Everything runs on-device. The network is used only for the update the user
  starts from the menu (ADR 16); do not add another use, and do not add
  telemetry or third-party packages; Apple frameworks only. Never loosen the
  signature checks in `SoftwareUpdate`: they are all that stands between a
  download and running it.
- Swift 6 language mode with complete strict concurrency. Fix data-race
  diagnostics properly instead of silencing them.
- Keep the module boundaries in `Package.swift`: `HotkeyKit`, `AudioCapture`,
  `Transcription`, `TextInsertion`, `Cleanup`, `ActivityLog`,
  `SoftwareUpdate` know nothing about each other; only the `Sokki` target
  wires them together. `SokkiInputMethod` depends on `TextInsertion` alone.
- One `SpeechTranscriber` is bound to one `SpeechAnalyzer` for its whole
  lifetime. Never attach a transcriber to a second analyzer (runtime trap).
- Tools come from `mise.toml` (`mise install`); do not add `brew install` steps.
  Verify with `task check` and `task app`; run the `.app`, not the bare
  binary, when a change touches permissions or the hotkey.
- Comments in English, only where the reason is not obvious from the code.
- Conventional Commits, single line, no attribution trailers.
- Decisions that are hard to reverse live in `docs/adr` (Nygard format, one
  per file). Read the relevant record before changing the speech engine,
  hotkey model, insertion method, settings location, signing, automation
  surface, activity log, or network use; a changed decision gets a new
  superseding record. Before marking such a PR ready, review it against the
  ADRs with the `adr-review` skill (`.agents/skills/adr-review/`).
- Releases: every PR gets type, `area/*`, and `bump:*` labels automatically
  (branch type `feature` → `bump:minor`, other types → `bump:patch`, a `!:`
  title or a `BREAKING CHANGE: ` footer line → `bump:major`); swap the `bump:*` label
  before merging to override. To release, run the Release workflow from the
  Actions tab: it builds and signs the app, attaches the zip to the draft, then
  publishes it. Releases are immutable, so a bad release is superseded by a new
  one, never edited; never push tags by hand.
