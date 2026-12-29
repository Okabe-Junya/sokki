#!/bin/sh
# Builds the tip of main, signs and notarizes it on this Mac, attaches the disk
# image to the draft release, and publishes the draft (ADR 18). A published
# release cannot be changed, so everything is attached before publishing.
#
# Usage: release.sh [tag]
#   tag   draft release to publish (default: the single existing draft)
# Needs a "Developer ID Application" identity in the keychain and the
# notarytool profile that scripts/notarize.sh reads.
set -eu

repo=Okabe-Junya/sokki
identity="Developer ID Application"
root=$(cd "$(dirname "$0")/.." && pwd)
cd "$root"

fail() {
  echo "error: $1" >&2
  exit 1
}

git fetch --quiet origin main
[ -z "$(git status --porcelain)" ] || fail "the working tree has uncommitted changes"
head=$(git rev-parse HEAD)
[ "$head" = "$(git rev-parse origin/main)" ] || fail "HEAD is not the tip of origin/main"

tag=${1:-}
if [ -z "$tag" ]; then
  tag=$(gh release list --repo "$repo" --json tagName,isDraft \
    --jq '[.[] | select(.isDraft)] | if length == 1 then .[0].tagName else error("expected exactly one draft release, found \(length)") end')
fi
[ "$(gh release view "$tag" --repo "$repo" --json isDraft --jq .isDraft)" = true ] \
  || fail "$tag is not a draft release"

app=build/Sokki.app
dmg=build/Sokki.dmg

VERSION=$tag sh scripts/build-app.sh "$identity"
codesign --verify --strict --deep "$app"
sh scripts/notarize.sh "$app"
spctl --assess --type execute --verbose "$app"

# The image keeps one name across releases so that
# releases/latest/download/Sokki.dmg always points at the newest one.
sh scripts/make-dmg.sh "$app" "$dmg" "$identity"
sh scripts/notarize.sh "$dmg"
spctl --assess --type open --context context:primary-signature --verbose "$dmg"
# Run inside build/ so the checksum file names the image without a directory.
(cd build && shasum -a 256 Sokki.dmg > Sokki.dmg.sha256)

printf 'Publish %s from %s? This cannot be undone. [y/N] ' "$tag" "$head"
read -r answer
[ "$answer" = y ] || fail "not published; $dmg is built and notarized"

gh release upload "$tag" "$dmg" "$dmg.sha256" --repo "$repo" --clobber
# Publishing creates the tag at the commit that was just built.
gh release edit "$tag" --repo "$repo" --draft=false --latest --target "$head"
