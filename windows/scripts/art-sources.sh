#!/bin/bash
# Lists the Mac app's files that make up the art for one icon, and puts what can't be used whole in $1.
# Fails if they no longer look as expected. scripts/build.ps1 does the same on Windows.
set -euo pipefail
root=$(cd "$(dirname "$0")/../.." && pwd)
# The outline of an icon is shared; loading it from a Mac's icons isn't.
marker='/// Loads icon shapes'
grep -q "^$marker" "$root/Sources/Kudzu/Art/IconShape.swift"
sed -e "\|^$marker|,\$d" -e 's/^import AppKit/import CoreGraphics/' -e 's/^import QuickLookThumbnailing/import Foundation/' "$root/Sources/Kudzu/Art/IconShape.swift" > "$1/IconShape.swift"
echo "$1/IconShape.swift"
echo "$root/Sources/Kudzu/Scenery.swift"
echo "$root/Sources/Kudzu/Relic.swift"
# FindPainter, VistaPainter and WorldPainter need more of the app, and nothing here needs them yet.
ls "$root"/Sources/Kudzu/Art/*.swift | grep -v -e IconShape -e FindPainter -e VistaPainter -e WorldPainter
