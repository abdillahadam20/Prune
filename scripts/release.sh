#!/bin/sh
# Builds dist/Prune.dmg for Apple silicon and Intel, and points the Homebrew cask at it.
#   VERSION=0.2.0 ./scripts/release.sh
# Uploads nothing. Attach the dmg to a GitHub release tagged v$VERSION, then commit Casks/prune.rb.
set -eu
cd "$(dirname "$0")/.."

VERSION="${VERSION:-0.1.0}"
UNIVERSAL=1 VERSION="$VERSION" ./scripts/bundle.sh

STAGE="$(mktemp -d)"
trap 'rm -rf "$STAGE"' EXIT
cp -R dist/Prune.app "$STAGE/"
ln -s /Applications "$STAGE/Applications"
hdiutil create -volname Prune -srcfolder "$STAGE" -format UDZO -ov -quiet dist/Prune.dmg

SHA="$(shasum -a 256 dist/Prune.dmg | cut -d' ' -f1)"
sed -i '' -e "s/^  version .*/  version \"$VERSION\"/" -e "s/^  sha256 .*/  sha256 \"$SHA\"/" Casks/prune.rb
echo "dist/Prune.dmg $VERSION $SHA"
