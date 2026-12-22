import Foundation

/// Where a dragged window would land.
public struct Drop: Equatable, Sendable {
    public let area: Area
    public let title: String
    public let screen: Screen
}

public enum Drag {
    /// How close to the screen's edge the pointer must be, and how much of an edge belongs to its corner.
    static let margin = 4.0, corner = 120.0

    /// Whether a window went from one frame to the other by being moved, not by having an edge pulled.
    public static func isMove(from a: CGRect, to b: CGRect) -> Bool {
        if a.origin == b.origin { return false }
        if a.size == b.size { return true }
        // Pulling the left or top edge moves the corner too, but the opposite edge stays
        let pulledX = a.minX == b.minX || abs(a.maxX - b.maxX) < 1, pulledY = a.minY == b.minY || abs(a.maxY - b.maxY) < 1
        return !(pulledX && pulledY)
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
