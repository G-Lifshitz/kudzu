// Stands in for Foundation, of which the art only needs maths and geometry.
// The real one would add tens of megabytes to the download.
@_exported import CRT

public typealias CGFloat = Double
public typealias TimeInterval = Double

public struct CGPoint: Equatable {
    public var x, y: Double
    public init(x: Double, y: Double) { self.x = x; self.y = y }
    public static let zero = CGPoint(x: 0, y: 0)
}

public struct CGSize: Equatable {
    public var width, height: Double
    public init(width: Double, height: Double) { self.width = width; self.height = height }
    public static let zero = CGSize(width: 0, height: 0)
}

/// Always given with a positive size here.
public struct CGRect: Equatable {
    public var origin: CGPoint, size: CGSize
    public init(x: Double, y: Double, width: Double, height: Double) { origin = CGPoint(x: x, y: y); size = CGSize(width: width, height: height) }
    public init(x: Int, y: Int, width: Int, height: Int) { self.init(x: Double(x), y: Double(y), width: Double(width), height: Double(height)) }
    public init(origin: CGPoint, size: CGSize) { self.origin = origin; self.size = size }
    public static let zero = CGRect(x: 0.0, y: 0.0, width: 0.0, height: 0.0)
    public var width: Double { size.width }
    public var height: Double { size.height }
    public var minX: Double { origin.x }
    public var minY: Double { origin.y }
    public var midX: Double { origin.x + size.width / 2 }
    public var midY: Double { origin.y + size.height / 2 }
    public var maxX: Double { origin.x + size.width }
    public var maxY: Double { origin.y + size.height }
    public func insetBy(dx: Double, dy: Double) -> CGRect { CGRect(x: minX + dx, y: minY + dy, width: width - dx * 2, height: height - dy * 2) }
    public func offsetBy(dx: Double, dy: Double) -> CGRect { CGRect(x: minX + dx, y: minY + dy, width: width, height: height) }
}

extension String {
    /// Only ever asked of single words.
    public var capitalized: String { prefix(1).uppercased() + dropFirst().lowercased() }
}
