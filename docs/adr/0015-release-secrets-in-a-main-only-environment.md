# ADR 15: Release Secrets in a Main-Only Environment

Date: 2026-11-30

## Status

Superseded by ADR 18 on 2026-12-30: signing and notarization move from CI to the maintainer's Mac.

Supersedes ADR 14.

## Context

ADR 14 signs and notarizes releases in CI and keeps the Developer ID certificate and the App Store Connect API key in repository secrets. Any workflow run in this repository can read a repository secret, including a run on a branch other than `main` whose workflow file the branch itself changed. Today only the author and the Renovate app push branches, so nothing has leaked, but the signing key is the one secret whose leak lets someone ship malware under the author's name, and its exposure should not rest on who happens to push.

A GitHub environment releases its secrets only to jobs that name it, and its deployment branch policy can limit those jobs to `main`. The Release workflow already runs from `main` only.

## Decision

We will sign releases with the author's Developer ID Application certificate, using the hardened runtime, a secure timestamp, and an entitlement for microphone input, and notarize and staple every release in CI with an App Store Connect API key. A release that is not notarized fails the workflow instead of shipping. The certificate and the API key live in the secrets of a `release` environment that only `main` can deploy to, and only the Release job names that environment; no repository secret holds them. `scripts/pack-identity.sh` packs a new or renewed certificate. Local builds keep accepting any identity, and every build uses the hardened runtime so local and released apps behave alike.

## Consequences

Positive: a workflow changed on another branch cannot read the signing key or the API key; ADR 14's positive consequences carry over unchanged.

Negative: the five secrets have to be entered again under the environment, because a secret's value cannot be read back; ADR 14's negative consequences (the fee, the renewals, the changed designated requirement) carry over unchanged.

Neutral: each Release run appears as a deployment to `release`; App Intents stay off until a new record revisits ADR 9's intents, as under ADR 14.
