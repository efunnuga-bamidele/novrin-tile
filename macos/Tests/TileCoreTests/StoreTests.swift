import Foundation
import NovrinKit
import Testing
@testable import TileCore

@MainActor @Suite struct StoreTests {
    let folder = AppFolder(url: FileManager.default.temporaryDirectory.appendingPathComponent("tile-" + UUID().uuidString))
    private func done() { try? FileManager.default.removeItem(at: folder.url) }

    @Test func keepsShortcutsZonesAndSettings() throws {
        defer { done() }
        let s = TileStore(folder: folder)
        #expect(s.zones.map(\.name) == Zone.examples.map(\.name) && s.shortcuts.count == Command.allCases.count)
        let combo = KeyCombo(keyCode: 18, option: true, control: true), zone = try #require(s.zones.first)
        s.setShortcut(combo, for: .zone(zone.id))
        s.setShortcut(nil, for: .command(.centre))
        s.update { $0.gap = 12; $0.edges = false }
        s.deleteZone(s.zones[1].id)
        let again = TileStore(folder: folder)
        #expect(again.settings == s.settings && again.zones == s.zones && again.zones.count == 2 && again.zones[0].shortcut == combo)
        #expect(again.settings.shortcuts["centre"] == nil && again.problem == nil)
        #expect(again.user(of: combo, except: .command(.fill)) == zone.name && again.user(of: combo, except: .zone(zone.id)) == nil)
        #expect(again.user(of: Command.fill.usualShortcut, except: .zone(zone.id)) == "Fill the screen")
    }

    @Test func anEmptyListOfZonesStaysEmpty() {
        defer { done() }
        let s = TileStore(folder: folder)
        for z in s.zones { s.deleteZone(z.id) }
        #expect(TileStore(folder: folder).zones.isEmpty)
    }

    @Test func badFiles() throws {
        defer { done() }
        try folder.create()
        try folder.write(Data("{\"gap\": 900}".utf8), to: "settings.json")
        try folder.write(Data("not json".utf8), to: "zones.json")
        let s = TileStore(folder: folder)
        #expect(s.settings.gap == 60 && s.settings.edges && s.settings.shortcuts.count == Command.allCases.count)
        #expect(s.problem?.contains("zones") == true && s.zones.count == 3)
    }

    @Test func zonesStayOnTheGrid() throws {
        var z = Zone(name: "A", left: 10, top: -4, width: 9, height: 0)
        #expect(z.left == 10 && z.top == 0 && z.width == 2 && z.height == 1)
        z.place(left: 11)
        #expect(z.width == 1)
        let text = #"{"id":"6F0E0F5C-6E37-4A5E-9C1E-0C4B8A1A0001","name":"B","left":99,"top":0,"width":-5,"height":12}"#
        let read = try JSONDecoder().decode(Zone.self, from: Data(text.utf8))
        #expect(read.left == 11 && read.width == 1 && read.area.touchesRight)
    }
}
