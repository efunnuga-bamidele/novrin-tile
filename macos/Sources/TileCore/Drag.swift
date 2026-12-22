import Foundation

/// Where a dragged window would land.
public struct Drop: Equatable, Sendable {
    public let area: Area
    public let title: String
    public let screen: Screen
}

/// A window as macOS lists them, front to back.
public struct ListedWindow: Equatable, Sendable {
    public let id: UInt32
    public let app: Int32
    public let layer: Int
    public let alpha: Double
    public let frame: CGRect
    public init(id: UInt32, app: Int32, layer: Int, alpha: Double, frame: CGRect) {
        self.id = id
        self.app = app
        self.layer = layer
        self.alpha = alpha
        self.frame = frame
    }
}

public enum Drag {
    /// The ordinary window on top at a point, or nil on a menu, a palette or the desktop.
    /// The Dock keeps an invisible window over the whole screen, and so do screen dimmers; the pointer goes through those.
    public static func window(at p: CGPoint, in list: [ListedWindow], screens: [Screen], own: Int32) -> ListedWindow? {
        let top = list.first { w in
            w.alpha > 0 && w.frame.contains(p) && !(w.layer != 0 && screens.contains { w.frame.insetBy(dx: -1, dy: -1).contains($0.frame) })
        }
        return top.flatMap { $0.layer == 0 && $0.app != own ? $0 : nil }
    }

    /// Where macOS's own snapping may act. Wider than Tile's margin, to be sure.
    public static func isNearEdge(_ p: CGPoint, in screens: [Screen]) -> Bool {
        screen(at: p, in: screens).map { !$0.frame.insetBy(dx: 12, dy: 12).contains(p) } ?? false
    }

    /// How close to the screen's edge the pointer must be, and how much of an edge belongs to its corner.
    static let margin = 4.0, corner = 120.0

    /// Whether a window went from one frame to the other by being moved, not by having an edge pulled.
    public static func isMove(from a: CGRect, to b: CGRect) -> Bool {
        if a.origin == b.origin { return false }
        if a.size == b.size { return true }
        // Pulling the left or top edge moves the corner too, but the opposite edge stays. With ⌥ the middle stays,
        // or, once one side is stopped by the menu bar, both sides still go outwards.
        func pulled(_ low: Double, _ high: Double, _ newLow: Double, _ newHigh: Double) -> Bool {
            low == newLow || abs(high - newHigh) < 1 || abs(low + high - newLow - newHigh) <= 2 || (newLow < low && newHigh > high)
        }
        return !(pulled(a.minX, a.maxX, b.minX, b.maxX) && pulled(a.minY, a.maxY, b.minY, b.maxY))
    }

    public static func screen(at p: CGPoint, in screens: [Screen]) -> Screen? {
        // At the far edges the pointer can be exactly on the border
        screens.first { $0.frame.contains(p) } ?? screens.first { $0.frame.insetBy(dx: -1, dy: -1).contains(p) }
    }

    /// Sides give halves, corners quarters, the top the whole screen and the bottom thirds.
    public static func edge(at p: CGPoint, in screens: [Screen]) -> Drop? {
        guard let s = screen(at: p, in: screens) else { return nil }
        let f = s.frame
        let left = p.x - f.minX, right = f.maxX - p.x, top = p.y - f.minY, bottom = f.maxY - p.y
        guard min(left, right, top, bottom) <= margin else { return nil }
        let command: Command
        switch (left <= corner, right <= corner, top <= corner, bottom <= corner) {
        case (true, _, true, _): command = .topLeft
        case (true, _, _, true): command = .bottomLeft
        case (_, true, true, _): command = .topRight
        case (_, true, _, true): command = .bottomRight
        default:
            if top <= margin { command = .fill }
            else if left <= margin { command = .leftHalf }
            else if right <= margin { command = .rightHalf }
            else { command = [.leftThird, .centreThird, .rightThird][min(2, Int(left / f.width * 3))] }
        }
        return command.area.map { Drop(area: $0, title: command.title, screen: s) }
    }

    public static func zone(at p: CGPoint, in screens: [Screen], zones: [Zone]) -> Drop? {
        guard let s = screen(at: p, in: screens), s.visible.width > 0, s.visible.height > 0,
              let z = Zone.at((p.x - s.visible.minX) / s.visible.width, (p.y - s.visible.minY) / s.visible.height, in: zones) else { return nil }
        return Drop(area: z.area, title: z.name, screen: s)
    }
}
