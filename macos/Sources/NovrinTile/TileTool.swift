import AppKit
import NovrinKit
import Observation
import TileCore

/// Tile as a whole: shortcuts, dragging, the permission, and moving windows.
@MainActor @Observable final class TileTool {
    let store: TileStore
    private(set) var allowed = AXIsProcessTrusted()
    private(set) var systemSnaps = SystemSnapping.isOn
    /// VoiceOver uses ⌃⌥ itself, so Tile leaves those shortcuts to it.
    private(set) var voiceOver = NSWorkspace.shared.isVoiceOverEnabled
    /// Shortcuts another app holds, by the name they are registered under.
    private(set) var taken = Set<String>()
    private(set) var refusal: Refusal?
    @ObservationIgnored var showWindow: () -> Void = {}
    @ObservationIgnored private var registered = Set<String>()
    @ObservationIgnored private let remote = RemoteWindows()
    @ObservationIgnored private let own = OwnWindows()
    @ObservationIgnored private lazy var watcher = DragWatcher(tool: self)
    @ObservationIgnored private var timer: Timer?

    /// Both snapping at the edges would move the window twice, so Tile stands back while macOS does it.
    var edgesActive: Bool { store.settings.edges && !systemSnaps }

    init(folder: AppFolder) { store = TileStore(folder: folder) }

    func start() {
        registerAll()
        refresh()
        // macOS does not say when the permission is given or its own snapping is switched
        timer = Timer.scheduledTimer(withTimeInterval: 2, repeats: true) { [weak self] _ in MainActor.assumeIsolated { self?.refresh() } }
        timer?.tolerance = 1
    }

    func refresh() {
        let now = AXIsProcessTrusted(), snaps = SystemSnapping.isOn, speaks = NSWorkspace.shared.isVoiceOverEnabled
        if now != allowed { allowed = now; refusal = nil }
        if snaps != systemSnaps { systemSnaps = snaps }
        if speaks != voiceOver { voiceOver = speaks; registerAll() }
        watcher.isOn = allowed && (edgesActive || (store.settings.zones && !store.zones.isEmpty))
        watcher.tidy()
    }

    func askPermission() {
        // The constant kAXTrustedCheckOptionPrompt is a global variable, which Swift 6 does not allow here
        _ = AXIsProcessTrustedWithOptions(["AXTrustedCheckOptionPrompt": true] as CFDictionary)
    }

    // MARK: Shortcuts

    /// Whether pressing the shortcut reaches Tile now.
    func works(_ owner: TileStore.Owner) -> Bool { !taken.contains(owner.name) && store.shortcuts.contains { $0.owner == owner && !leftToVoiceOver($0.combo) } }

    private func leftToVoiceOver(_ c: KeyCombo) -> Bool { voiceOver && c.control && c.option }

    private func registerAll() {
        for name in registered { HotKeys.shared.remove(name) }
        registered = []
        taken = []
        for (owner, combo) in store.shortcuts where !leftToVoiceOver(combo) { if !register(combo, owner) { taken.insert(owner.name) } }
    }

    private func register(_ combo: KeyCombo, _ owner: TileStore.Owner) -> Bool {
        guard HotKeys.shared.set(combo, for: owner.name, action: { [weak self] in self?.run(owner) }) else { return false }
        registered.insert(owner.name)
        return true
    }

    /// Returns a message when the shortcut cannot be used; the old one then stays.
    func setShortcut(_ combo: KeyCombo, for owner: TileStore.Owner) -> String? {
        if let other = store.user(of: combo, except: owner) { return "Already used for “\(other)”" }
        if store.shortcuts.contains(where: { $0.owner == owner && $0.combo == combo }), registered.contains(owner.name) { return nil }
        if leftToVoiceOver(combo) { return "VoiceOver uses ⌃⌥" }
        if HotKeys.isMacShortcut(combo) { return "macOS uses \(combo.label)" }
        guard register(combo, owner) else { return "\(combo.label) is taken by another app" }
        taken.remove(owner.name)
        store.setShortcut(combo, for: owner)
        return nil
    }

    func clearShortcut(for owner: TileStore.Owner) {
        HotKeys.shared.remove(owner.name)
        registered.remove(owner.name)
        taken.remove(owner.name)
        store.setShortcut(nil, for: owner)
    }

    func usualShortcuts() {
        let usual = TileSettings().shortcuts
        store.update { $0.shortcuts = usual }
        // A zone given one of them in the meantime keeps its place on the list, but the command has the keys
        for z in store.zones where z.shortcut.map({ usual.values.contains($0) }) == true { store.setShortcut(nil, for: .zone(z.id)) }
        registerAll()
    }

    func deleteZone(_ id: UUID) {
        clearShortcut(for: .zone(id))
        store.deleteZone(id)
        refresh()
    }

    // MARK: Moving

    func run(_ owner: TileStore.Owner) {
        switch owner {
        case .command(let c): move(Move(c))
        case .zone(let id): if let z = store.zones.first(where: { $0.id == id }) { move(.area(z.area)) }
        }
    }

    private func move(_ move: Move) {
        guard let app = NSWorkspace.shared.frontmostApplication else { return NSSound.beep() }
        let screens = NSScreen.all, gap = store.settings.gap
        if app.processIdentifier == getpid() {
            guard let window = NSApp.keyWindow ?? NSApp.mainWindow else { return finish(.noWindow) }
            return finish(own.move(window, move, screens: screens, gap: gap))
        }
        let pid = app.processIdentifier
        Task { finish(await remote.move(app: pid, move, screens: screens, gap: gap)) }
    }

    func drop(_ drop: Drop, app: pid_t, at place: CGRect, before: CGRect) {
        let screens = NSScreen.all, gap = store.settings.gap
        Task {
            try? await Task.sleep(for: .milliseconds(60))       // the app is still finishing the drag
            finish(await remote.move(app: app, at: place, .drop(drop), screens: screens, gap: gap, before: before))
        }
    }

    private func finish(_ r: Refusal?) {
        refusal = r
        guard let r else { return }
        NSSound.beep()
        if r == .noPermission { showWindow() }
    }
}
