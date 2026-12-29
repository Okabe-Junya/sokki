#!/bin/sh
# Notarizes an app or a disk image and staples the ticket, so a downloaded
# copy opens without a Gatekeeper prompt.
#
# Usage: notarize.sh <app or dmg>
# Environment:
#   NOTARY_PROFILE  notarytool keychain profile (default sokki-notary), created
#                   once with `xcrun notarytool store-credentials`
set -eu

target=$1
profile=${NOTARY_PROFILE:-sokki-notary}

dir=$(mktemp -d "${TMPDIR:-/tmp}/notarize.XXXXXX")
trap 'rm -rf "$dir"' EXIT

# The notary service takes archives and disk images, not bare bundles.
case $target in
  *.app)
    upload="$dir/app.zip"
    ditto -c -k --keepParent "$target" "$upload"
    ;;
  *) upload=$target ;;
esac
xcrun notarytool submit "$upload" --keychain-profile "$profile" --wait \
  --output-format json > "$dir/result.json"
cat "$dir/result.json"

if ! grep -q '"status" *: *"Accepted"' "$dir/result.json"; then
  id=$(sed -n 's/.*"id" *: *"\([^"]*\)".*/\1/p' "$dir/result.json")
  xcrun notarytool log "$id" --keychain-profile "$profile" || true
  exit 1
fi

xcrun stapler staple "$target"
xcrun stapler validate "$target"
