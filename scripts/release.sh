#!/bin/sh
# Builds dist/Prune.dmg for Apple silicon and Intel, and points the Homebrew cask at it.
#   VERSION=0.2.0 ./scripts/release.sh
# Uploads nothing. Attach the dmg to a GitHub release tagged v$VERSION, then commit and push the tap.
# The cask lives in github.com/abdillahadam20/homebrew-tap, cloned next to this repo (or set TAP).
set -eu
cd "$(dirname "$0")/.."

VERSION="${VERSION:-$(sed -n 's/^version = "\(.*\)"/\1/p' windows/Cargo.toml)}"
# The same certificate for every release, or macOS takes each update for a new app and asks for
# every permission again. It is self-made and lives only in the maintainer's keychain.
SIGN_IDENTITY="${SIGN_IDENTITY:-Prune Code Signing}"
if [ "$SIGN_IDENTITY" != "-" ] && ! security find-identity -p codesigning | grep -qF "$SIGN_IDENTITY"; then
  echo "No certificate \"$SIGN_IDENTITY\" in the keychain. SIGN_IDENTITY=- builds without one, not for a release." >&2
  exit 1
fi
UNIVERSAL=1 VERSION="$VERSION" SIGN_IDENTITY="$SIGN_IDENTITY" ./scripts/bundle.sh

STAGE="$(mktemp -d)"
trap 'rm -rf "$STAGE"' EXIT
cp -R dist/Prune.app "$STAGE/"
ln -s /Applications "$STAGE/Applications"
cp packaging/Prune.icns "$STAGE/.VolumeIcon.icns"
# The window with the arrow. See packaging/dmg-layout.py.
mkdir "$STAGE/.background"
cp packaging/dmg-background.tiff "$STAGE/.background/background.tiff"
cp packaging/dmg-DS_Store "$STAGE/.DS_Store"

# The opened disk shows Prune's icon, which can only be switched on while the disk is writable.
# The .dmg file itself cannot have one: a download loses a file's own icon.
WORK="$(mktemp -d)"
trap 'rm -rf "$STAGE" "$WORK"' EXIT
hdiutil create -volname Prune -fs HFS+ -srcfolder "$STAGE" -format UDRW -ov -quiet "$WORK/rw.dmg"
mkdir "$WORK/disk"
hdiutil attach -quiet -nobrowse -mountpoint "$WORK/disk" "$WORK/rw.dmg"
SetFile -a C "$WORK/disk" || { hdiutil detach -quiet "$WORK/disk"; exit 1; }
hdiutil detach -quiet "$WORK/disk"
hdiutil convert "$WORK/rw.dmg" -format UDZO -ov -quiet -o dist/Prune.dmg

SHA="$(shasum -a 256 dist/Prune.dmg | cut -d' ' -f1)"
TAP="${TAP:-../homebrew-tap}"
CASK="$TAP/Casks/prune.rb"
if [ -f "$CASK" ]; then
  sed -i '' -e "s/^  version .*/  version \"$VERSION\"/" -e "s/^  sha256 .*/  sha256 \"$SHA\"/" "$CASK"
  echo "Updated $CASK"
else
  echo "No tap at $TAP: put this version and sha256 in its Casks/prune.rb yourself" >&2
fi
echo "dist/Prune.dmg $VERSION $SHA"
