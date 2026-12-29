# ADR 16: Update Check Only on Request

Date: 2026-12-29

## Status

Accepted

## Context

A running copy of Sokki has no way to learn that a newer release exists. ADR 8 planned to announce updates in the menu by comparing the latest release tag with the running version; that was never built, and ADRs 14 and 15 did not carry the sentence over. ADR 2 rules out a Sparkle-style updater.

Until now the app has made no network request at all, which is the simplest possible evidence for the promise that audio and text never leave the Mac. Finding out about a release needs one request to a server. A check that runs at launch or on a timer would make every copy contact that server unasked, and from the outside such a request cannot be told apart from telemetry.

## Decision

We will make one network request, and only when the user picks "Check for Updates…" in the menu: the app asks GitHub's API for the latest release of this repository and compares its tag with the running version. Nothing is requested at launch, on a timer, or in the background. The request carries no identifier, no setting, and nothing derived from audio or text, and it replaces the default user agent, which would carry the build number and the macOS version. The answer is shown in the menu, and the only address the app opens from it is the fixed releases page, never one taken from the response. The request lives in its own module, `UpdateCheck`, built on `URLSession`; no other module uses the network.

## Consequences

Positive: a user can find out about a release without leaving the app; the app stays silent on the network unless asked, and that stays easy to audit because there is one call site.

Negative: there is no proactive notice, so a user who never asks never learns about a fix; GitHub sees the IP address of whoever checks; the app now depends on the shape of one GitHub API response.

Neutral: installing stays manual, since the item opens the releases page; a check that runs unasked, or an installer inside the app, needs a new record.
