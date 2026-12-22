import NovrinUI
import SwiftUI
import TileCore

/// The user's zones: drag on the picture of the screen to draw one, click one to change it.
struct ZonesPage: View {
    let tool: TileTool
    @State private var selected: UUID?
    @State private var drawing: (from: CGPoint, to: CGPoint)?
    @State private var deleting: Zone?

    private var store: TileStore { tool.store }
    private var zone: Zone? { store.zones.first { $0.id == selected } }

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                PageHead("Zones", note: "Drag on the screen below to draw a place of your own.").padding(.bottom, 4)
                canvas
                if let zone { form(zone) } else {
                    Text(store.zones.isEmpty ? "No zones yet." : "Click a zone to name it, give it a shortcut or change its size.").foregroundStyle(Tone.secondary).frame(minHeight: 40)
                }
                Button("Add a zone") { add(left: 3, top: 3, width: 6, height: 6) }.buttonStyle(.chip)
                Text(store.settings.zones ? "To use a zone, hold ⇧ while you drag a window, and let go over it." : "Dragging into zones is switched off in Settings. Shortcuts still work.").font(.system(size: 13)).foregroundStyle(Tone.secondary)
            }
            .frame(maxWidth: 680).padding(.horizontal, 40).padding(.bottom, 40).frame(maxWidth: .infinity)
        }
        .confirmationDialog("Delete “\(deleting?.name ?? "")”?", isPresented: Binding { deleting != nil } set: { if !$0 { deleting = nil } }, presenting: deleting) { z in
            Button("Delete", role: .destructive) { tool.deleteZone(z.id); selected = nil }
        }
    }

    private var canvas: some View {
        let shape = NSScreen.main?.visibleFrame.size ?? CGSize(width: 16, height: 10)
        return GeometryReader { geo in
            let size = geo.size, cell = CGSize(width: size.width / Double(Zone.grid), height: size.height / Double(Zone.grid))
            ZStack(alignment: .topLeading) {
                RoundedRectangle(cornerRadius: 12).fill(.black.opacity(0.28))
                Path { p in
                    for i in 1..<Zone.grid {
                        p.move(to: CGPoint(x: Double(i) * cell.width, y: 0)); p.addLine(to: CGPoint(x: Double(i) * cell.width, y: size.height))
                        p.move(to: CGPoint(x: 0, y: Double(i) * cell.height)); p.addLine(to: CGPoint(x: size.width, y: Double(i) * cell.height))
                    }
                }
                .stroke(.white.opacity(0.09))
                ForEach(store.zones.sorted { $0.width * $0.height > $1.width * $1.height }) { z in
                    box(z, cell, selected: z.id == selected)
                }
                if let drawing, let new = Self.drawn(drawing.from, drawing.to, cell) { box(new, cell, selected: true) }
            }
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 0).onChanged { v in
                drawing = hypot(v.translation.width, v.translation.height) > 8 ? (v.startLocation, v.location) : nil
            }.onEnded { v in
                if hypot(v.translation.width, v.translation.height) > 8, let new = Self.drawn(v.startLocation, v.location, cell) {
                    add(left: new.left, top: new.top, width: new.width, height: new.height)
                } else { selected = Zone.at(v.location.x / size.width, v.location.y / size.height, in: store.zones)?.id }
                drawing = nil
            })
        }
        .aspectRatio(shape.width / max(shape.height, 1), contentMode: .fit).frame(maxHeight: 330)
    }

    private static func drawn(_ a: CGPoint, _ b: CGPoint, _ cell: CGSize) -> Zone? {
        guard cell.width > 0, cell.height > 0 else { return nil }
        func range(_ p: Double, _ q: Double, _ c: Double) -> (Int, Int) {
            let last = Double(Zone.grid) - 0.001
            let low = Int(min(max(min(p, q) / c, 0), last)), high = Int(min(max(max(p, q) / c, 0), last))
            return (low, high - low + 1)
        }
        let x = range(a.x, b.x, cell.width), y = range(a.y, b.y, cell.height)
        return Zone(name: "", left: x.0, top: y.0, width: x.1, height: y.1)
    }

    private func add(left: Int, top: Int, width: Int, height: Int) {
        let names = Set(store.zones.map(\.name))
        let name = (1...).lazy.map { "Zone \($0)" }.first { !names.contains($0) } ?? "Zone"
        let z = Zone(name: name, left: left, top: top, width: width, height: height)
        store.put(z)
        selected = z.id
        tool.refresh()
    }

    private func box(_ z: Zone, _ cell: CGSize, selected: Bool) -> some View {
        RoundedRectangle(cornerRadius: 9).fill(Palette.violet.main.opacity(selected ? 0.75 : 0.4))
            .overlay(RoundedRectangle(cornerRadius: 9).strokeBorder(.white.opacity(selected ? 0.95 : 0.4), lineWidth: selected ? 2 : 1))
            .overlay { Text(z.name).font(.system(size: 13, weight: .semibold)).lineLimit(1).padding(4) }
            .frame(width: Double(z.width) * cell.width - 4, height: Double(z.height) * cell.height - 4)
            .offset(x: Double(z.left) * cell.width + 2, y: Double(z.top) * cell.height + 2)
            .accessibilityElement(children: .ignore).accessibilityLabel(z.name).accessibilityAddTraits(selected ? [.isButton, .isSelected] : .isButton)
            .accessibilityAction { self.selected = z.id }
    }

    private func form(_ z: Zone) -> some View {
        Card {
            SettingRow("Name") {
                TextField("Name", text: Binding { zone?.name ?? "" } set: { new in change { $0.name = new } }).textFieldStyle(.roundedBorder).labelsHidden().frame(width: 220)
            }
            SettingRow("Shortcut") { OwnerShortcut(tool: tool, owner: .zone(z.id), title: z.name, combo: z.shortcut).id(z.id) }       // a new field, so recording never passes to another zone
            HStack(spacing: 18) {
                step("From left", z.left, 0...(Zone.grid - 1)) { v in change { $0.place(left: v) } }
                step("From top", z.top, 0...(Zone.grid - 1)) { v in change { $0.place(top: v) } }
                step("Width", z.width, 1...(Zone.grid - z.left)) { v in change { $0.place(width: v) } }
                step("Height", z.height, 1...(Zone.grid - z.top)) { v in change { $0.place(height: v) } }
                Spacer(minLength: 0)
                Button("Delete…") { deleting = z }.buttonStyle(.chip)
            }
            Text("Sizes are in twelfths of the screen.").font(.system(size: 12)).foregroundStyle(Tone.secondary)
        }
    }

    private func change(_ edit: (inout Zone) -> Void) {
        guard var z = zone else { return }
        edit(&z)
        store.put(z)
    }

    private func step(_ label: String, _ value: Int, _ range: ClosedRange<Int>, _ set: @escaping (Int) -> Void) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label).font(.system(size: 12)).foregroundStyle(Tone.secondary)
            HStack(spacing: 6) {
                Text("\(value)").monospacedDigit().frame(width: 20, alignment: .trailing)
                Stepper(label, value: Binding { value } set: { set($0) }, in: range).labelsHidden()
            }
        }
    }
}
