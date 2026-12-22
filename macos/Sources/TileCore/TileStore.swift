import Foundation
import NovrinKit
import Observation

public struct TileSettings: Codable, Equatable, Sendable {
    /// By command; a command without an entry has no shortcut.
    public var shortcuts: [String: KeyCombo]
    public var gap = 0.0
    public var edges = true
    public var zones = true
    public static let gaps = 0.0...60

    public init() { shortcuts = Dictionary(uniqueKeysWithValues: Command.allCases.map { ($0.rawValue, $0.usualShortcut) }) }

    public init(from decoder: Decoder) throws {
        self.init()
        let c = try decoder.container(keyedBy: CodingKeys.self)
        shortcuts = try c.decodeIfPresent([String: KeyCombo].self, forKey: .shortcuts) ?? shortcuts
        gap = min(max(try c.decodeIfPresent(Double.self, forKey: .gap) ?? gap, Self.gaps.lowerBound), Self.gaps.upperBound)
        edges = try c.decodeIfPresent(Bool.self, forKey: .edges) ?? edges
        zones = try c.decodeIfPresent(Bool.self, forKey: .zones) ?? zones
    }
}

/// Settings and zones, each in its own file.
@MainActor @Observable public final class TileStore {
    public private(set) var settings = TileSettings()
    public private(set) var zones: [Zone] = []
    public var problem: String?
    @ObservationIgnored private let settingsFile: JSONStore<TileSettings>
    @ObservationIgnored private let zonesFile: JSONStore<[Zone]>
    /// Files that are there but cannot be read; saving would lose them.
    @ObservationIgnored private var locked = Set<String>()

    public init(folder: AppFolder) {
        settingsFile = JSONStore(folder: folder, name: "settings.json")
        zonesFile = JSONStore(folder: folder, name: "zones.json")
        settings = load(settingsFile, "settings") ?? TileSettings()
        zones = load(zonesFile, "zones", first: Zone.examples) ?? []
    }

    private func load<T>(_ file: JSONStore<T>, _ what: String, first: T? = nil) -> T? {
        do {
            switch try file.load() {
            case .value(let v): return v
            case .missing: return first
            case .damaged(let kept):
                report("The \(what) could not be read, so Tile started again without them. The old file is kept as “\(kept.lastPathComponent)”.")
                return first
            }
        } catch {
            locked.insert(file.name)
            report("The \(what) could not be opened. Changes to them will not be saved. \(error.localizedDescription)")
            return first
        }
    }

    private func report(_ text: String) { problem = [problem, text].compactMap { $0 }.joined(separator: "\n") }

    private func save<T>(_ value: T, _ file: JSONStore<T>) {
        guard !locked.contains(file.name) else { return }
        do { try file.save(value) } catch { problem = "Tile could not save your changes. \(error.localizedDescription)" }
    }

    public func update(_ change: (inout TileSettings) -> Void) {
        var new = settings
        change(&new)
        guard new != settings else { return }
        settings = new
        save(new, settingsFile)
    }

    public func put(_ zone: Zone) {
        if let i = zones.firstIndex(where: { $0.id == zone.id }) {
            guard zones[i] != zone else { return }
            zones[i] = zone
        } else { zones.append(zone) }
        save(zones, zonesFile)
    }

    public func deleteZone(_ id: UUID) {
        zones.removeAll { $0.id == id }
        save(zones, zonesFile)
    }

    /// What a shortcut belongs to: a command or a zone.
    public enum Owner: Hashable, Sendable {
        case command(Command), zone(UUID)
        /// The name it is registered under.
        public var name: String {
            switch self {
            case .command(let c): c.rawValue
            case .zone(let id): "zone:" + id.uuidString
            }
        }
    }

    public var shortcuts: [(owner: Owner, combo: KeyCombo)] {
        Command.allCases.compactMap { c in settings.shortcuts[c.rawValue].map { (.command(c), $0) } } + zones.compactMap { z in z.shortcut.map { (.zone(z.id), $0) } }
    }

    /// The title of whatever else in Tile already has this shortcut.
    public func user(of combo: KeyCombo, except owner: Owner) -> String? {
        shortcuts.first { $0.combo == combo && $0.owner != owner }.flatMap { found in
            switch found.owner {
            case .command(let c): c.title
            case .zone(let id): zones.first { $0.id == id }?.name
            }
        }
    }

    public func setShortcut(_ combo: KeyCombo?, for owner: Owner) {
        switch owner {
        case .command(let c): update { $0.shortcuts[c.rawValue] = combo }
        case .zone(let id):
            guard var z = zones.first(where: { $0.id == id }) else { return }
            z.shortcut = combo
            put(z)
        }
    }
}
