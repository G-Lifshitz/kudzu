#!/bin/bash
# Draws a few plants with the real Core Graphics on a Mac and keeps a coarse copy of each in
# Tests/Reference.h, so the Windows tests can tell whether the same art comes out there.
# Run it again when the art changes. Opens no windows.
set -euo pipefail
cd "$(dirname "$0")/.."
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
./scripts/art-sources.sh "$work" > "$work/sources.txt"
cat > "$work/main.swift" <<'SWIFT'
import CoreGraphics
print("#pragma once\n// Made by scripts/mac-reference.sh. Each plant at 160 pixels, averaged over a grid of 20 by 20: red, green, blue, alpha.\nstruct Reference { unsigned seed; int days; const char* grid; };\nstatic const Reference references[] = {")
for (seed, days) in [(5, 14), (6, 46), (7, 100), (8, 130)] as [(UInt32, Int)] {
    let image = PlantPainter.image(Plant(seed: seed, shape: .stack), days: days, style: .botanical, scale: 1)!
    let b = Brush(size: 160, scale: 1)!
    b.draw(image, x: 0, y: 0, size: 160)
    let px = b.ctx.data!.assumingMemoryBound(to: UInt8.self)
    var grid = ""
    for gy in 0..<20 { for gx in 0..<20 { for c in 0..<4 {
        var sum = 0
        for y in 0..<8 { for x in 0..<8 { sum += Int(px[((gy * 8 + y) * 160 + gx * 8 + x) * 4 + c]) } }
        let hex = String(sum / 64, radix: 16)
        grid += hex.count < 2 ? "0" + hex : hex
    }}}
    print("    {\(seed), \(days), \"\(grid)\"},")
}
print("};")
SWIFT
swiftc -O -swift-version 5 -module-name Reference $(cat "$work/sources.txt") "$work/main.swift" -o "$work/draw"
"$work/draw" > Tests/Reference.h
