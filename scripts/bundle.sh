#!/bin/sh
# Builds dist/Prune.app for this Mac, or with UNIVERSAL=1 for Apple silicon and Intel.
#   VERSION=0.2.0 ./scripts/bundle.sh
#   SIGN_IDENTITY="Developer ID Application: ..." ./scripts/bundle.sh
set -eu
cd "$(dirname "$0")/.."

# Both apps carry the same number, so an app someone builds does not offer an update to the version it already is.
VERSION="${VERSION:-$(sed -n 's/^version = "\(.*\)"/\1/p' windows/Cargo.toml)}"
APP="dist/Prune.app"

# Building both at once needs Xcode, so each gets its own build and lipo joins them.
if [ "${UNIVERSAL:-}" ]; then ARCHS="arm64 x86_64"; else ARCHS="$(uname -m)"; fi
BINS=""
for ARCH in $ARCHS; do
  set -- -c release --product PruneApp --triple "$ARCH-apple-macosx14.0" --scratch-path ".build/$ARCH"
  swift build "$@"
  BINS="$BINS $(swift build "$@" --show-bin-path)/PruneApp"
done

rm -rf dist/Prune.app
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
# shellcheck disable=SC2086 # one word per architecture
lipo -create $BINS -output "$APP/Contents/MacOS/Prune"
cp packaging/Prune.icns LICENSE "$APP/Contents/Resources/"
cp packaging/Info.plist "$APP/Contents/Info.plist"
plutil -replace CFBundleShortVersionString -string "$VERSION" "$APP/Contents/Info.plist"
plutil -replace CFBundleVersion -string "$(git rev-list --count HEAD 2>/dev/null || echo 1)" "$APP/Contents/Info.plist"

# Without an identity the signature is "ad hoc": fine on this Mac, but macOS forgets
# granted permissions whenever the app is rebuilt.
codesign --force --options runtime --entitlements packaging/Prune.entitlements --sign "${SIGN_IDENTITY:--}" "$APP"
codesign --verify --strict "$APP"
echo "$APP $VERSION"
