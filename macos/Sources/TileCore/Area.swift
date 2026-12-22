import Foundation

/// A part of a screen, in fractions of it, from the top left.
public struct Area: Equatable, Hashable, Sendable {
    public let x, y, width, height: Double
    public init(_ x: Double, _ y: Double, _ width: Double, _ height: Double) {
        self.x = x
        self.y = y
        self.width = width
        self.height = height
    }
    public static let whole = Area(0, 0, 1, 1)

    // 1/3 + 1/3 + 1/3 may miss 1 by a hair
    var touchesLeft: Bool { x < 1e-6 }
    var touchesTop: Bool { y < 1e-6 }
    var touchesRight: Bool { x + width > 1 - 1e-6 }
    var touchesBottom: Bool { y + height > 1 - 1e-6 }

    /// Where a window goes on a screen. `gap` is the space at the screen's edges and between two windows.
    /// Neighbouring areas round the line they share the same way, so they never overlap.
    public func frame(in screen: CGRect, gap: Double = 0) -> CGRect {
        let outer = gap.rounded(), before = (gap / 2).rounded(.down), after = outer - before
        let left = (screen.minX + x * screen.width).rounded() + (touchesLeft ? outer : before)
        let top = (screen.minY + y * screen.height).rounded() + (touchesTop ? outer : before)
        let right = (screen.minX + (x + width) * screen.width).rounded() - (touchesRight ? outer : after)
        let bottom = (screen.minY + (y + height) * screen.height).rounded() - (touchesBottom ? outer : after)
        return CGRect(x: left, y: top, width: max(1, right - left), height: max(1, bottom - top))
    }

    /// Where a window belongs that did not take the size asked for, as with a smallest size: against the same
    /// edges of the screen, and as much on the screen as possible.
    func position(of size: CGSize, target: CGRect, in screen: CGRect) -> CGPoint {
        func along(_ start: Double, _ length: Double, _ actual: Double, _ low: Double, _ high: Double, _ atLow: Bool, _ atHigh: Bool) -> Double {
            let wanted = atLow && atHigh ? start + (length - actual) / 2 : atHigh ? start + length - actual : start
            return max(low, min(wanted, high - actual)).rounded()
        }
        return CGPoint(x: along(target.minX, target.width, size.width, screen.minX, screen.maxX, touchesLeft, touchesRight),
                       y: along(target.minY, target.height, size.height, screen.minY, screen.maxY, touchesTop, touchesBottom))
    }
}

/// A screen, measured from the top left of the main one, as windows are.
public struct Screen: Equatable, Sendable {
    public let frame: CGRect
    /// Without the menu bar and the Dock.
    public let visible: CGRect
    public init(frame: CGRect, visible: CGRect) {
        self.frame = frame
        self.visible = visible
    }

    /// AppKit measures from the bottom left of the main screen, whose height is `mainHeight`. Works both ways.
    public static func flip(_ r: CGRect, mainHeight: Double) -> CGRect { CGRect(x: r.minX, y: mainHeight - r.maxY, width: r.width, height: r.height) }

    /// The screen that shows most of the window, or else the nearest.
    static func index(of window: CGRect, in screens: [Screen]) -> Int? {
        func shown(_ s: Screen) -> Double {
            let r = s.frame.intersection(window)
            return r.isNull ? 0 : r.width * r.height
        }
        func distance(_ s: Screen) -> Double { hypot(s.frame.midX - window.midX, s.frame.midY - window.midY) }
        return screens.indices.max { a, b in
            let x = shown(screens[a]), y = shown(screens[b])
            return x == y ? distance(screens[a]) > distance(screens[b]) : x < y
        }
    }

    /// Left to right, then top to bottom.
    static func ordered(_ screens: [Screen]) -> [Screen] { screens.sorted { ($0.frame.minX, $0.frame.minY) < ($1.frame.minX, $1.frame.minY) } }
}
