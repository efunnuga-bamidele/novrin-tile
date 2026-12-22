import AppKit
import SwiftUI
import TileCore

/// macOS's own snapping at the edges (Desktop & Dock settings), there since macOS 15.
enum SystemSnapping {
    static var isOn: Bool {
        guard ProcessInfo.processInfo.operatingSystemVersion.majorVersion >= 15, let d = UserDefaults(suiteName: "com.apple.WindowManager") else { return false }
        return ["EnableTilingByEdgeDrag", "EnableTopTilingByEdgeDrag"].contains { d.object(forKey: $0) as? Bool ?? true }
    }
    @MainActor static func openSettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.Desktop-Settings.extension") { NSWorkspace.shared.open(url) }
    }
}

/// Follows windows dragged in other apps. It only looks at where windows are, never at what is in them.
@MainActor final class DragWatcher {
    private struct Dragged { let id: CGWindowID; let app: pid_t; let start: CGRect }
    private let tool: TileTool
    private let preview = Preview()
    private var monitor: Any?
    private var pressed: CGPoint?
    private var dragged: Dragged?
    private var drop: Drop?

    init(tool: TileTool) { self.tool = tool }

    var isOn: Bool {
        get { monitor != nil }
        set {
            guard newValue != isOn else { return }
            if let monitor { NSEvent.removeMonitor(monitor) }
            monitor = newValue ? NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .leftMouseDragged, .leftMouseUp, .flagsChanged]) { [weak self] event in
                MainActor.assumeIsolated { self?.handle(event) }
            } : nil
            if !newValue { end() }
        }
    }

    private func handle(_ event: NSEvent) {
        let mouse = NSEvent.mouseLocation, p = CGPoint(x: mouse.x, y: NSScreen.mainHeight - mouse.y)
        switch event.type {
        case .leftMouseDown:
            end()
            pressed = p
        case .leftMouseDragged, .flagsChanged:
            guard let pressed else { return }
            if dragged == nil, event.type == .leftMouseDragged {
                guard let found = Self.window(at: pressed) else { self.pressed = nil; return }      // the desktop, the Dock, a menu
                dragged = found
            }
            follow(p, shift: event.modifierFlags.contains(.shift))
        case .leftMouseUp:
            if let dragged, let drop, let now = Self.frame(of: dragged.id), Drag.isMove(from: dragged.start, to: now) {
                tool.drop(drop, app: dragged.app, at: now, before: dragged.start)
            }
            end()
        default: break
        }
    }

    private func follow(_ p: CGPoint, shift: Bool) {
        guard let dragged else { return }
        let screens = NSScreen.all, zones = shift && tool.store.settings.zones ? tool.store.zones : []
        var new = zones.isEmpty ? nil : Drag.zone(at: p, in: screens, zones: zones)
        if new == nil, zones.isEmpty, tool.edgesActive { new = Drag.edge(at: p, in: screens) }
        // Only a window that has really moved is being dragged; selecting text to the edge is not
        guard new != nil || !zones.isEmpty, let now = Self.frame(of: dragged.id), Drag.isMove(from: dragged.start, to: now) else {
            drop = nil
            preview.hide()
            return
        }
        drop = new
        if let screen = new?.screen ?? Drag.screen(at: p, in: screens) { preview.show(on: screen, drop: new, zones: zones, gap: tool.store.settings.gap) }
    }

    private func end() {
        (pressed, dragged, drop) = (nil, nil, nil)
        preview.hide()
    }

    private static func list(_ options: CGWindowListOption, _ id: CGWindowID) -> [[String: Any]] { CGWindowListCopyWindowInfo(options, id) as? [[String: Any]] ?? [] }
    private static func bounds(_ info: [String: Any]) -> CGRect? { (info[kCGWindowBounds as String] as? NSDictionary).flatMap { CGRect(dictionaryRepresentation: $0) } }
    private static func frame(of id: CGWindowID) -> CGRect? { list(.optionIncludingWindow, id).first.flatMap(bounds) }

    /// The window drawn on top at a point, if it is an ordinary one of another app.
    private static func window(at p: CGPoint) -> Dragged? {
        for info in list([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) {
            guard let frame = bounds(info), frame.contains(p), (info[kCGWindowAlpha as String] as? Double ?? 1) > 0,
                  let id = info[kCGWindowNumber as String] as? CGWindowID, let app = info[kCGWindowOwnerPID as String] as? pid_t, app != getpid() else { continue }
            return info[kCGWindowLayer as String] as? Int == 0 ? Dragged(id: id, app: app, start: frame) : nil
        }
        return nil
    }
}

/// Shows where the window would land.
@MainActor private final class Preview {
    private struct Shown: Equatable { let screen: Screen; let drop: Drop?; let zones: [Zone]; let gap: Double }
    private var shown: Shown?
    private lazy var panel: NSPanel = {
        let p = NSPanel(contentRect: .zero, styleMask: [.nonactivatingPanel, .borderless], backing: .buffered, defer: true)
        p.title = "Novrin Tile preview"
        p.level = .floating
        p.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient, .ignoresCycle]
        p.isOpaque = false
        p.backgroundColor = .clear
        p.hasShadow = false
        p.ignoresMouseEvents = true
        p.hidesOnDeactivate = false
        p.isReleasedWhenClosed = false
        return p
    }()

    func show(on screen: Screen, drop: Drop?, zones: [Zone], gap: Double) {
        let new = Shown(screen: screen, drop: drop, zones: zones, gap: gap)
        guard new != shown else { return }
        shown = new
        panel.setFrame(Screen.flip(screen.visible, mainHeight: NSScreen.mainHeight), display: false)
        panel.contentView = NSHostingView(rootView: PreviewView(size: screen.visible.size, drop: drop?.area, zones: zones, gap: gap))
        panel.orderFrontRegardless()
    }

    func hide() {
        guard shown != nil else { return }
        shown = nil
        panel.orderOut(nil)
    }
}

struct PreviewView: View {
    let size: CGSize
    let drop: Area?
    let zones: [Zone]
    let gap: Double

    var body: some View {
        ZStack(alignment: .topLeading) {
            ForEach(zones) { box($0.area, chosen: $0.area == drop) }
            if let drop, !zones.contains(where: { $0.area == drop }) { box(drop, chosen: true) }
        }
        .frame(width: size.width, height: size.height, alignment: .topLeading)
        .accessibilityHidden(true)
    }

    private func box(_ area: Area, chosen: Bool) -> some View {
        let r = area.frame(in: CGRect(origin: .zero, size: size), gap: max(gap, 6))
        return RoundedRectangle(cornerRadius: 14).fill(Color(hex: 0x2AA195).opacity(chosen ? 0.42 : 0.14))
            .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(.white.opacity(chosen ? 0.95 : 0.5), lineWidth: chosen ? 3 : 1.5))
            .frame(width: r.width, height: r.height).offset(x: r.minX, y: r.minY)
    }
}
