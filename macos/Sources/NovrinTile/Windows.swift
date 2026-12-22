import AppKit
import TileCore

/// A window of another app, through macOS's accessibility service. Calls wait for that app, so they stay off the main thread.
struct RemoteWindow: MovableWindow {
    let element: AXUIElement

    static func == (a: Self, b: Self) -> Bool { CFEqual(a.element, b.element) }
    func hash(into hasher: inout Hasher) { hasher.combine(CFHash(element)) }

    static func read(_ element: AXUIElement, _ name: String) -> CFTypeRef? {
        var value: CFTypeRef?
        return AXUIElementCopyAttributeValue(element, name as CFString, &value) == .success ? value : nil
    }

    private func value<T: BitwiseCopyable>(_ name: String, _ type: AXValueType, _ empty: T) -> T? {
        guard let v = Self.read(element, name), CFGetTypeID(v) == AXValueGetTypeID() else { return nil }
        var out = empty
        return AXValueGetValue(unsafeDowncast(v, to: AXValue.self), type, &out) ? out : nil
    }

    var frame: CGRect? {
        guard let p = value("AXPosition", .cgPoint, CGPoint.zero), let s = value("AXSize", .cgSize, CGSize.zero) else { return nil }
        return CGRect(origin: p, size: s)
    }
    var isFullScreen: Bool { Self.read(element, "AXFullScreen") as? Bool ?? false }
    var canMove: Bool {
        var can = DarwinBoolean(false)
        return AXUIElementIsAttributeSettable(element, "AXPosition" as CFString, &can) == .success && can.boolValue
    }

    func setPosition(_ p: CGPoint) {
        var p = p
        if let v = AXValueCreate(.cgPoint, &p) { AXUIElementSetAttributeValue(element, "AXPosition" as CFString, v) }
    }
    func setSize(_ s: CGSize) {
        var s = s
        if let v = AXValueCreate(.cgSize, &s) { AXUIElementSetAttributeValue(element, "AXSize" as CFString, v) }
    }
}

/// Moves other apps' windows, one after another.
actor RemoteWindows {
    private var tiler = Tiler<RemoteWindow>()

    /// An app that hangs must not hold up the next move for long. Set on this element, the limit counts for all.
    init() { AXUIElementSetMessagingTimeout(AXUIElementCreateSystemWide(), 1) }

    /// `at` is where the window is now, for a dragged one; otherwise it is the app's window in front.
    func move(app pid: pid_t, at place: CGRect? = nil, _ move: Move, screens: [Screen], gap: Double, before: CGRect? = nil) -> Refusal? {
        guard AXIsProcessTrusted() else { return .noPermission }
        let app = AXUIElementCreateApplication(pid)
        guard let window = place.map({ Self.window(of: app, at: $0) }) ?? Self.front(of: app) else { return .noWindow }
        // With this on, as some assistive apps set it, apps slide their windows and report places on the way
        let sliding = "AXEnhancedUserInterface" as CFString
        let slides = RemoteWindow.read(app, "AXEnhancedUserInterface") as? Bool == true
        if slides { AXUIElementSetAttributeValue(app, sliding, kCFBooleanFalse) }
        defer { if slides { AXUIElementSetAttributeValue(app, sliding, kCFBooleanTrue) } }
        return tiler.move(window, move, screens: screens, gap: gap, before: before)
    }

    private static func front(of app: AXUIElement) -> RemoteWindow? {
        for name in ["AXFocusedWindow", "AXMainWindow"] {
            var value: CFTypeRef?
            let answer = AXUIElementCopyAttributeValue(app, name as CFString, &value)
            if answer == .cannotComplete { return nil }
            if answer == .success, let value, CFGetTypeID(value) == AXUIElementGetTypeID() { return RemoteWindow(element: unsafeDowncast(value, to: AXUIElement.self)) }
        }
        return nil
    }

    private static func window(of app: AXUIElement, at place: CGRect) -> RemoteWindow? {
        for element in RemoteWindow.read(app, "AXWindows") as? [AXUIElement] ?? [] {
            var value: CFTypeRef?
            if AXUIElementCopyAttributeValue(element, "AXPosition" as CFString, &value) == .cannotComplete { return nil }       // it hangs; the others would too
            if let f = RemoteWindow(element: element).frame, abs(f.minX - place.minX) <= 2, abs(f.minY - place.minY) <= 2, abs(f.width - place.width) <= 2, abs(f.height - place.height) <= 2 { return RemoteWindow(element: element) }
        }
        return nil
    }
}

/// Tile's own window. macOS stops an app that moves its own windows the way above from another thread.
@MainActor final class OwnWindows {
    private var tiler = Tiler<OwnWindow>()
    func move(_ window: NSWindow, _ move: Move, screens: [Screen], gap: Double) -> Refusal? { tiler.move(OwnWindow(window: window), move, screens: screens, gap: gap) }
}

struct OwnWindow: @preconcurrency MovableWindow {
    let window: NSWindow
    @MainActor var frame: CGRect? { Screen.flip(window.frame, mainHeight: NSScreen.mainHeight) }
    @MainActor var isFullScreen: Bool { window.styleMask.contains(.fullScreen) }
    @MainActor var canMove: Bool { window.isMovable }
    @MainActor func setPosition(_ p: CGPoint) { window.setFrameTopLeftPoint(NSPoint(x: p.x, y: NSScreen.mainHeight - p.y)) }
    @MainActor func setSize(_ s: CGSize) {
        guard window.styleMask.contains(.resizable) else { return }
        let size = NSSize(width: max(s.width, window.minSize.width), height: max(s.height, window.minSize.height))
        window.setFrame(NSRect(x: window.frame.minX, y: window.frame.maxY - size.height, width: size.width, height: size.height), display: true)
    }
}

extension NSScreen {
    /// The first screen is the one with the menu bar, where measuring starts.
    static var mainHeight: Double { (screens.first?.frame.height).map(Double.init) ?? 0 }
    static var all: [Screen] { screens.map { Screen(frame: Screen.flip($0.frame, mainHeight: mainHeight), visible: Screen.flip($0.visibleFrame, mainHeight: mainHeight)) } }
}
