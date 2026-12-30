import CoreGraphics
import Foundation

// What the C++ side can ask of the art. The C declarations are in App/Art.h.

private func hold(_ o: AnyObject) -> UnsafeMutableRawPointer { Unmanaged.passRetained(o).toOpaque() }

/// Unlike `hashValue`, the same on every launch, and the same as `stableHash` on the Mac.
@_cdecl("kudzu_seed")
public func plantSeed(_ name: UnsafePointer<UInt8>, _ count: Int32) -> UInt32 {
    UnsafeBufferPointer(start: name, count: Int(count)).reduce(UInt32(5381)) { ($0 &<< 5) &+ $0 &+ UInt32($1) }
}

/// A plant for an icon with this picture: rows from the top, blue, green, red and alpha, multiplied by alpha.
/// Without a usable picture it gets the outline of a sheet of paper.
@_cdecl("kudzu_plant")
public func makePlant(_ seed: UInt32, _ bgra: UnsafePointer<UInt8>?, _ width: Int32, _ height: Int32) -> UnsafeMutableRawPointer {
    var shape: IconShape?
    if let bgra, width > 0, height > 0 {
        shape = IconShape(CGImage(width: Int(width), height: Int(height), bytes: Array(UnsafeBufferPointer(start: bgra, count: Int(width * height) * 4))))
    }
    return hold(Plant(seed: seed, shape: shape ?? .stack))
}

@_cdecl("kudzu_free")
public func freePlant(_ plant: UnsafeMutableRawPointer) { Unmanaged<Plant>.fromOpaque(plant).release() }

/// Pixels along each side of a plant's picture, for an icon `icon` pixels wide.
@_cdecl("kudzu_side")
public func plantSide(_ icon: Double) -> Int32 { Int32((PlantPainter.box * icon / 64).rounded(.up)) }

/// How many pixels of it stick out on each side of the icon.
@_cdecl("kudzu_padding")
public func plantPadding(_ icon: Double) -> Double { PlantPainter.padding * icon / 64 }

@_cdecl("kudzu_bloom_seconds")
public func bloomSeconds() -> Double { PlantPainter.bloomDuration }

/// Draws a plant into `out`, which has room for `kudzu_side` squared pixels. `bloom` runs from 0 to 1 while it
/// goes up in flowers, and is below zero otherwise. False if there is nothing to see.
@_cdecl("kudzu_draw")
public func drawPlant(_ plant: UnsafeMutableRawPointer, _ days: Int32, _ icon: Double, _ bloom: Double, _ out: UnsafeMutablePointer<UInt8>) -> Bool {
    let plant = Unmanaged<Plant>.fromOpaque(plant).takeUnretainedValue()
    guard let image = PlantPainter.image(plant, days: Int(days), style: .botanical, scene: .jungle, scale: icon / 64,
                                         moment: bloom < 0 ? .still : .bloom(t: bloom, squirrel: false)) else { return false }
    return copy(image, out)
}

/// A leaf for the notification area.
@_cdecl("kudzu_leaf")
public func drawLeaf(_ side: Int32, _ out: UnsafeMutablePointer<UInt8>) {
    guard let b = Brush(size: 32, scale: Double(side) / 32) else { return }
    TropicPainter.monstera(b, 16, 30, 28, lean: 0, .botanical, tone: 0)
    if let image = b.image { _ = copy(image, out) }
}

/// Windows wants blue first.
private func copy(_ image: CGImage, _ out: UnsafeMutablePointer<UInt8>) -> Bool {
    var any = false
    for i in stride(from: 0, to: image.bytes.count, by: 4) {
        out[i] = image.bytes[i + 2]; out[i + 1] = image.bytes[i + 1]; out[i + 2] = image.bytes[i]; out[i + 3] = image.bytes[i + 3]
        any = any || image.bytes[i + 3] > 0
    }
    return any
}
