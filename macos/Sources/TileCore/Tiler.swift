import Foundation

/// A window that can be moved. The real ones belong to other apps, which may refuse or answer late.
public protocol MovableWindow: Hashable {
    /// Nil when the app gives no answer.
    var frame: CGRect? { get }
    var isFullScreen: Bool { get }
    var canMove: Bool { get }
    func setPosition(_ p: CGPoint)
    func setSize(_ s: CGSize)
}

public enum Refusal: Error, Equatable, Sendable {
    case noPermission, noWindow, fullScreen, fixed, oneScreen, nothingToRestore

    public var message: String {
        switch self {
        case .noPermission: "Tile needs your permission to move windows."
        case .noWindow: "The app in front has no window that Tile can move."
        case .fullScreen: "That window is in full screen. Leave full screen first."
        case .fixed: "That app does not let its window be moved."
        case .oneScreen: "There is only one screen."
        case .nothingToRestore: "Tile has not moved that window."
        }
    }
}

public enum Move: Equatable, Sendable {
    case area(Area)
    case drop(Drop)
    case centre, restore, nextScreen, previousScreen

    public init(_ c: Command) {
        switch c {
        case .centre: self = .centre
        case .restore: self = .restore
        case .nextScreen: self = .nextScreen
        case .previousScreen: self = .previousScreen
        default: self = .area(c.area ?? .whole)
        }
    }
}

/// Works out where a window goes, moves it, and remembers where it was.
public struct Tiler<Window: MovableWindow> {
    private struct Memory { let original: CGRect; var placed: CGRect; var area: Area?; let order: Int }
    private var memory: [Window: Memory] = [:]
    private var count = 0
    static var limit: Int { 100 }

    public init() {}

    /// `before` is where the window was when a drag began.
    public mutating func move(_ window: Window, _ move: Move, screens: [Screen], gap: Double, before: CGRect? = nil) -> Refusal? {
        guard let now = window.frame, let i = Screen.index(of: now, in: screens) else { return .noWindow }
        if window.isFullScreen { return .fullScreen }
        guard window.canMove else { return .fixed }
        let screen = screens[i]
        // Moved or resized by hand since: that is the new place to go back to
        let known = memory[window].flatMap { Self.near($0.placed, before ?? now) ? $0 : nil }
        let original = known?.original ?? before ?? now

        switch move {
        case .area(let area): place(window, area, on: screen, gap, original)
        case .drop(let drop): place(window, drop.area, on: drop.screen, gap, original)
        case .centre:
            let v = screen.visible, size = CGSize(width: min(now.width, v.width), height: min(now.height, v.height))
            put(window, CGRect(x: (v.midX - size.width / 2).rounded(), y: (v.midY - size.height / 2).rounded(), width: size.width, height: size.height), now)
            remember(window, original, nil)
        case .restore:
            guard let known else { return .nothingToRestore }
            put(window, Self.reachable(known.original, screens), now)
            memory[window] = nil
        case .nextScreen, .previousScreen:
            guard screens.count > 1 else { return .oneScreen }
            let all = Screen.ordered(screens)
            let next = all[((all.firstIndex(of: screen) ?? 0) + (move == .nextScreen ? 1 : all.count - 1)) % all.count]
            if let area = known?.area { place(window, area, on: next, gap, original); break }
            // The same place on the other screen, no larger than it
            let from = screen.visible, to = next.visible
            let size = CGSize(width: min(now.width, to.width), height: min(now.height, to.height))
            func along(_ start: Double, _ free: Double, _ newStart: Double, _ newFree: Double) -> Double { (newStart + (free > 0 ? min(max(start / free, 0), 1) : 0.5) * newFree).rounded() }
            put(window, CGRect(x: along(now.minX - from.minX, from.width - now.width, to.minX, to.width - size.width),
                               y: along(now.minY - from.minY, from.height - now.height, to.minY, to.height - size.height), width: size.width, height: size.height), now)
            remember(window, original, nil)
        }
        return nil
    }

    private mutating func place(_ window: Window, _ area: Area, on screen: Screen, _ gap: Double, _ original: CGRect) {
        let target = area.frame(in: screen.visible, gap: gap)
        put(window, target, window.frame)
        if let got = window.frame, abs(got.width - target.width) > 1 || abs(got.height - target.height) > 1 {
            window.setPosition(area.position(of: got.size, target: target, in: screen.visible))
        }
        remember(window, original, area)
    }

    /// macOS cuts a size down to the screen the window is on, so the size is set again after the move.
    private func put(_ window: Window, _ target: CGRect, _ now: CGRect?) {
        if now?.size != target.size { window.setSize(target.size) }
        window.setPosition(target.origin)
        if window.frame?.size != target.size { window.setSize(target.size) }
    }

    private mutating func remember(_ window: Window, _ original: CGRect, _ area: Area?) {
        guard let placed = window.frame else { return }
        count += 1
        memory[window] = Memory(original: original, placed: placed, area: area, order: count)
        if memory.count > Self.limit, let oldest = memory.min(by: { $0.value.order < $1.value.order }) { memory[oldest.key] = nil }
    }

    private static func near(_ a: CGRect, _ b: CGRect) -> Bool {
        abs(a.minX - b.minX) <= 2 && abs(a.minY - b.minY) <= 2 && abs(a.width - b.width) <= 2 && abs(a.height - b.height) <= 2
    }

    /// The screen a window came from may be gone.
    static func reachable(_ r: CGRect, _ screens: [Screen]) -> CGRect {
        let bar = CGRect(x: r.minX, y: r.minY, width: r.width, height: 28)
        if screens.contains(where: { let s = $0.visible.intersection(bar); return !s.isNull && s.width >= 60 && s.height >= 10 }) { return r }
        guard let i = Screen.index(of: r, in: screens) else { return r }
        let v = screens[i].visible, size = CGSize(width: min(r.width, v.width), height: min(r.height, v.height))
        return CGRect(x: max(v.minX, min(r.minX, v.maxX - size.width)), y: max(v.minY, min(r.minY, v.maxY - size.height)), width: size.width, height: size.height)
    }
}
