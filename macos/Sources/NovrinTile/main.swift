import AppKit
import TileCore
import NovrinKit
import NovrinUI
import SwiftUI

@MainActor @Observable final class Navigation {
    var section: String
    init() {
        section = "home"
        #if DEBUG
        section = ProcessInfo.processInfo.environment["NOVRIN_SECTION"] ?? section
        #endif
    }
}

struct RootView: View {
    let tool: TileTool
    @Bindable var navigation: Navigation
    private let sections = [
        AppSection("home", "Tile", emblem: .tile, palette: .teal),
        AppSection("zones", "Zones", emblem: .zones, palette: .violet),
        AppSection("shortcuts", "Shortcuts", emblem: .keys, palette: .orange),
        AppSection("settings", "Settings", emblem: .settings, palette: .indigo, atBottom: true),
    ]

    var body: some View {
        Shell(sections, current: $navigation.section) { id in
            VStack(spacing: 10) {
                if let problem = tool.store.problem {
                    HStack(spacing: 14) {
                        Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(Tone.warning).accessibilityHidden(true)
                        Text(problem).font(.system(size: 13, weight: .medium)).fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 0)
                        Button("Dismiss") { tool.store.problem = nil }.buttonStyle(.chip)
                    }
                    .padding(.horizontal, 14).padding(.vertical, 8).background(.white.opacity(0.1), in: .rect(cornerRadius: 12)).padding(.trailing, 8)
                }
                switch id {
                case "zones": ZonesPage(tool: tool)
                case "shortcuts": ShortcutsPage(tool: tool)
                case "settings": SettingsPage(tool: tool)
                default: home
                }
            }
        }
    }

    private var home: some View {
        VStack(spacing: 0) {
            IntroPage(.tile, title: "Tile", tagline: "Put windows exactly where you want them.", features: [
                "Halves, quarters and thirds by shortcut", "Zones you draw yourself", "Works across several screens", "Puts a window back where it was",
            ]) {
                Text(note).font(.system(size: 14)).foregroundStyle(tool.allowed && tool.refusal == nil ? Tone.secondary : Tone.warning).multilineTextAlignment(.center)
            }
            if tool.allowed { GoButton("Shortcuts") { navigation.section = "shortcuts" }.padding(.bottom, 18) } else { GoButton("Allow") { tool.askPermission() }.padding(.bottom, 18) }
        }
    }

    private var note: String {
        if !tool.allowed { return "Tile needs the Accessibility permission to move windows. Choose Allow, then switch on Novrin Tile." }
        if let refusal = tool.refusal { return refusal.message }
        guard let combo = tool.store.settings.shortcuts[Command.leftHalf.rawValue], tool.works(.command(.leftHalf)) else { return "See Shortcuts for the keys, or use the menu bar." }
        return "Try \(combo.label) in any app: its window takes the left half."
    }
}

@MainActor final class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate, NSMenuDelegate {
    private let navigation = Navigation()
    private let tool = TileTool(folder: AppFolder(app: "Novrin Tile"))
    private var status: NSStatusItem?
    private lazy var window: NSWindow = {
        let w = AppWindow.make(title: "Novrin Tile", content: RootView(tool: tool, navigation: navigation))
        w.delegate = self
        return w
    }()

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.mainMenu = MainMenu.make(app: "Novrin Tile")
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        item.button?.image = NSImage(systemSymbolName: "rectangle.split.2x1.fill", accessibilityDescription: "Novrin Tile")
        let menu = NSMenu()
        menu.delegate = self
        item.menu = menu
        status = item
        tool.showWindow = { [weak self] in self?.showWindow() }
        tool.start()
        let event = NSAppleEventManager.shared().currentAppleEvent
        let atLogin = event?.eventID == kAEOpenApplication && event?.paramDescriptor(forKeyword: keyAEPropData)?.enumCodeValue == keyAELaunchedAsLogInItem
        if !atLogin || tool.store.problem != nil || !tool.allowed { showWindow() }
        #if DEBUG
        Snapshot.runIfAsked(tool: tool, window: window)
        #endif
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool { showWindow(); return false }
    func windowWillClose(_ notification: Notification) { NSApp.setActivationPolicy(.accessory) }

    /// The Dock icon is there while the window is, as in Memory Guard.
    @objc private func showWindow() {
        NSApp.setActivationPolicy(.regular)
        window.makeKeyAndOrderFront(nil)
        NSApp.activate()
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        func add(_ title: String, _ owner: TileStore.Owner, _ combo: KeyCombo?) {
            let item = menu.addItem(withTitle: title, action: #selector(place(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = owner
            if let combo { item.badge = NSMenuItemBadge(string: combo.label) }
        }
        for group in Command.groups {
            for c in group.commands { add(c.title, .command(c), tool.store.settings.shortcuts[c.rawValue]) }
            menu.addItem(.separator())
        }
        if !tool.store.zones.isEmpty {
            for z in tool.store.zones { add(z.name.isEmpty ? "Zone" : z.name, .zone(z.id), z.shortcut) }
            menu.addItem(.separator())
        }
        menu.addItem(withTitle: "Open Novrin Tile", action: #selector(showWindow), keyEquivalent: "").target = self
        menu.addItem(withTitle: "Quit", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
    }

    @objc private func place(_ item: NSMenuItem) {
        if let owner = item.representedObject as? TileStore.Owner { tool.run(owner) }
    }
}

#if DEBUG
/// `NOVRIN_SNAPSHOT=out.png` draws the window, or with `NOVRIN_PREVIEW=1` the drop preview, to a file and quits.
@MainActor enum Snapshot {
    static func runIfAsked(tool: TileTool, window: NSWindow) {
        let environment = ProcessInfo.processInfo.environment
        guard let path = environment["NOVRIN_SNAPSHOT"] else { return }
        Task {
            try? await Task.sleep(for: .seconds(1.5))
            var view = window.contentView
            if environment["NOVRIN_PREVIEW"] != nil {
                let size = CGSize(width: 960, height: 600)
                let v = NSHostingView(rootView: PreviewView(size: size, drop: tool.store.zones.first?.area, zones: tool.store.zones, gap: 0).background(.gray))
                v.frame = CGRect(origin: .zero, size: size)
                view = v
            }
            if let view, let rep = view.bitmapImageRepForCachingDisplay(in: view.bounds) {
                view.cacheDisplay(in: view.bounds, to: rep)
                try? rep.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: path))
            }
            exit(0)
        }
    }
}
#endif

IconExport.runIfAsked(emblem: .tile, palette: .teal)
let delegate = AppDelegate()
NSApplication.shared.delegate = delegate
NSApp.setActivationPolicy(.accessory)
NSApp.run()
