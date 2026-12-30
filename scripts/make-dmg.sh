#!/bin/bash
# Makes a disk image to share: works on Apple silicon and Intel Macs.
# For a release, SIGN_AS=<fingerprint of a Developer ID certificate> NOTARY=<notarytool profile>
# has Apple check it too, so it opens without a warning.
set -euo pipefail
cd "$(dirname "$0")/.."
KEEP_PERMISSIONS=0 UNIVERSAL=1 ./scripts/build-app.sh
VERSION="$(plutil -extract CFBundleShortVersionString raw Resources/Info.plist)"
DMG="build/Kudzu-$VERSION.dmg"
TMP="$(mktemp -d)"; trap 'rm -rf "$TMP"' EXIT
if [ -n "${NOTARY:-}" ] && [ -z "${SIGN_AS:-}" ]; then echo "NOTARY needs SIGN_AS." >&2; exit 1; fi
# Apple checks a file, and its answer is attached to what was in it.
notarize() { # what to send, what to attach the answer to
  xcrun notarytool submit "$1" --keychain-profile "$NOTARY" --wait --timeout 30m | tee "$TMP.log"
  grep -q "status: Accepted" "$TMP.log" || { echo "Apple didn't accept $1." >&2; exit 1; }
  rm -f "$TMP.log"; xcrun stapler staple "$2"
}
if [ -n "${NOTARY:-}" ]; then
  # The app on its own as well, so it also opens on a Mac that's offline.
  ditto -c -k --keepParent build/Kudzu.app "$TMP.zip"
  notarize "$TMP.zip" build/Kudzu.app; rm -f "$TMP.zip"
fi
ditto "build/Kudzu.app" "$TMP/Kudzu.app"
ln -s /Applications "$TMP/Applications"
hdiutil create -quiet -ov -volname "Kudzu" -srcfolder "$TMP" -format UDZO "$DMG"
if [ -n "${SIGN_AS:-}" ]; then codesign --force --timestamp --sign "$SIGN_AS" "$DMG"; fi
if [ -n "${NOTARY:-}" ]; then notarize "$DMG" "$DMG"; fi
# The website links to this name, so every release needs both.
cp "$DMG" build/Kudzu.dmg
echo "Built: $DMG and build/Kudzu.dmg"
