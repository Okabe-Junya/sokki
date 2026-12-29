# ADR 16: Updates Only on Request

Date: 2026-12-30

## Status

Accepted

## Context

A running copy of Sokki has no way to learn that a newer release exists, and installing one means downloading the disk image and dragging the app by hand every time. ADR 8 planned to announce updates in the menu by comparing the latest release tag with the running version; that was never built, and ADRs 14 and 15 did not carry the sentence over. ADR 2 rules out a Sparkle-style updater.

Until now the app has made no network request at all, which is the simplest possible evidence for the promise that audio and text never leave the Mac. Finding and fetching a release needs requests to a server. A check that runs at launch or on a timer would make every copy contact that server unasked, and from the outside such a request cannot be told apart from telemetry.

Files fetched with `URLSession` carry no quarantine flag (ADR 14), so Gatekeeper never examines an update the app fetches itself. Whatever the app installs, the app has to verify.

## Decision

We will use the network for updates only, and only when the user asks. Picking "Check for Updates…" in the menu asks GitHub's API for the latest release of this repository and compares its tag with the running version. When a newer release exists, picking the item again downloads that release's disk image, replaces the running app with the copy inside it, and relaunches. Nothing is requested at launch, on a timer, or in the background.

The requests carry no identifier, no setting, and nothing derived from audio or text, and they replace the default user agent, which would carry the build number and the macOS version. The app fetches and opens only addresses it builds itself from the repository name and the version, never one taken from a response.

Before anything is installed, the disk image and the app inside it must each carry a valid Developer ID signature from the team that signed the running app, and the app must have Sokki's bundle identifier and the version that was offered. A build that no team signed does not install updates; it opens the releases page instead, and so does any install that fails.

The code lives in its own module, `SoftwareUpdate`, built on `URLSession`, the Security framework, and `hdiutil`; no other module uses the network.

## Consequences

Positive: an update takes two picks in the menu and no browser; the app stays silent on the network unless asked, and that stays easy to audit because the requests have one home; replacing a release's files or moving its tag is not enough to ship an update, because the signing key lives in the main-only environment of ADR 15.

Negative: there is no proactive notice, so a user who never asks never learns about a fix; GitHub sees the IP address of whoever checks; the app now contains code that replaces itself, where a mistake in verification is a path to running someone else's code; the install can be exercised end to end only between two real releases; a user who cannot write to the app's folder falls back to the releases page; someone who takes over the author's GitHub account can still merge to `main` and run the Release workflow, and what that signs passes every check here.

Neutral: a Homebrew cask for the app should declare that it updates itself; a check that runs unasked needs a new record.
