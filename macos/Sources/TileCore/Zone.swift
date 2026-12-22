import Foundation
import NovrinKit

/// A place of the user's own, on a grid of 12 by 12: that divides into halves, thirds, quarters and sixths.
public struct Zone: Codable, Equatable, Identifiable, Sendable {
    public static let grid = 12
    public let id: UUID
    public var name: String
    public var shortcut: KeyCombo?
    public private(set) var left, top, width, height: Int

    public init(id: UUID = UUID(), name: String, left: Int, top: Int, width: Int, height: Int, shortcut: KeyCombo? = nil) {
        self.id = id
        self.name = name
        self.shortcut = shortcut
        (self.left, self.top, self.width, self.height) = (0, 0, 1, 1)
        place(left: left, top: top, width: width, height: height)
    }

    /// From a file, which may hold anything.
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.init(id: try c.decode(UUID.self, forKey: .id), name: try c.decode(String.self, forKey: .name),
                  left: try c.decode(Int.self, forKey: .left), top: try c.decode(Int.self, forKey: .top),
                  width: try c.decode(Int.self, forKey: .width), height: try c.decode(Int.self, forKey: .height),
                  shortcut: try c.decodeIfPresent(KeyCombo.self, forKey: .shortcut))
    }

    /// Keeps the zone on the grid.
    public mutating func place(left: Int? = nil, top: Int? = nil, width: Int? = nil, height: Int? = nil) {
        self.left = min(max(0, left ?? self.left), Self.grid - 1)
        self.top = min(max(0, top ?? self.top), Self.grid - 1)
        self.width = min(max(1, width ?? self.width), Self.grid - self.left)
        self.height = min(max(1, height ?? self.height), Self.grid - self.top)
    }

    public var area: Area {
        let g = Double(Self.grid)
        return Area(Double(left) / g, Double(top) / g, Double(width) / g, Double(height) / g)
    }

    /// The smallest zone at a point given in fractions of the screen; of equals, the last drawn.
    public static func at(_ x: Double, _ y: Double, in zones: [Zone]) -> Zone? {
        let g = Double(grid)
        return zones.reversed().filter {
            x * g >= Double($0.left) && x * g < Double($0.left + $0.width) && y * g >= Double($0.top) && y * g < Double($0.top + $0.height)
        }.min { $0.width * $0.height < $1.width * $1.height }
    }

    public static let examples = [
        Zone(name: "Left side", left: 0, top: 0, width: 3, height: 12),
        Zone(name: "Wide middle", left: 3, top: 0, width: 6, height: 12),
        Zone(name: "Right side", left: 9, top: 0, width: 3, height: 12),
    ]
}
