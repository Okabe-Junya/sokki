#!/bin/sh
# Fails when a published release lacks the disk image. A release published
# from the draft by hand skips the Release workflow and ships nothing, and a
# published release cannot be changed, so the fix is a new release.
#
# Usage: check-release-assets.sh <owner/repo> <tag>
set -eu

repo=$1
tag=$2

if gh release view "$tag" --repo "$repo" --json assets --jq '.assets[].name' | grep -qx 'Sokki.dmg'; then
  echo "$tag carries Sokki.dmg"
  exit 0
fi

echo "::error::$tag was published without Sokki.dmg. Publish releases by running the Release workflow, which supersedes this one with the next draft." >&2
exit 1
