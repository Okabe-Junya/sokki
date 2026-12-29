# ADR 18: Sign Releases on the Maintainer's Mac

Date: 2026-12-30

## Status

Accepted

Supersedes ADR 15.

## Context

ADR 15 signs and notarizes releases in CI and keeps the Developer ID certificate and the App Store Connect API key in a GitHub environment that only `main` can deploy to. That stops a workflow on another branch from reading them. It does not stop someone who takes over the author's GitHub account: `main` takes a pull request without an approving review, the environment has no reviewer, and an administrator could remove either rule anyway. Such a person merges a change and runs the Release workflow, and CI signs and notarizes the result under the author's name.

ADR 16 made that worse. The app now installs a release itself after checking that the team that signed the running copy also signed the update, so a build signed that way reaches existing users through the menu, without a download page or a Gatekeeper prompt in between.

Three ways to close this were weighed. A reviewer on the environment from a second account is removable by the account that was taken over. A second key that only the updater checks, kept off GitHub, protects updates but not a first download, and adds a key whose loss ends updates. Moving the Developer ID key off GitHub covers both paths.

## Decision

We will sign and notarize releases on the maintainer's Mac. The Developer ID Application private key lives in that Mac's keychain, and the App Store Connect API key in a `notarytool` keychain profile; no GitHub secret, environment, or workflow holds either. One command builds the commit at the tip of `main`, signs it with the hardened runtime, a secure timestamp, and the microphone entitlement, notarizes and staples the app and the disk image, attaches the image to the draft release, and publishes the draft. A build that is not notarized stops the command instead of shipping.

CI keeps building, linting, and testing every change, and checks that a published release carries its disk image. Local builds keep accepting any identity, and every build uses the hardened runtime so local and released apps behave alike.

## Consequences

Positive: taking over the GitHub account no longer yields a build that Gatekeeper or the in-app updater accepts; the `release` environment, its five secrets, and the macOS release job go away.

Negative: a release needs the Mac that holds the key, and that Mac becomes the thing to protect and to back up; what is signed is whatever that Mac builds, so a compromised Mac ships a compromised release where CI built from a clean runner; the key was in GitHub's secret store until now, and removing it does not undo that exposure; ADR 14's negative consequences (the fee, the renewals) carry over unchanged.

Neutral: the tag is still created by publishing the draft, never pushed by hand; whoever takes over the account can still publish a release, but nothing the app or Gatekeeper accepts; App Intents stay off until a new record revisits ADR 9's intents, as under ADR 14.
