import NovrinKit
import NovrinUI
import SwiftUI
import TileCore

/// A shortcut with a button to remove it.
struct OwnerShortcut: View {
    let tool: TileTool
    let owner: TileStore.Owner
    let title: String
    let combo: KeyCombo?

    var body: some View {
        HStack(spacing: 6) {
            if tool.taken.contains(owner.name) { Text("Taken by another app").font(.system(size: 12)).foregroundStyle(Tone.warning) }
            ShortcutField(combo) { tool.setShortcut($0, for: owner) }
            Button { tool.clearShortcut(for: owner) } label: { Image(systemName: "xmark.circle.fill").frame(width: 24, height: 24).contentShape(Rectangle()) }
                .buttonStyle(.plain).foregroundStyle(Tone.secondary).opacity(combo == nil ? 0 : 1).disabled(combo == nil)
                .help("Remove the shortcut").accessibilityLabel("Remove the shortcut for \(title)")
        }
    }
}

struct ShortcutsPage: View {
    let tool: TileTool
    @State private var askUsual = false

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                PageHead("Shortcuts", note: "They work in every app. Click one to change it. If another window app uses the same keys, Tile may take them over.").padding(.bottom, 8)
                if tool.voiceOver { Text("VoiceOver is on and uses ⌃⌥, so Tile leaves the shortcuts with those keys to it.").foregroundStyle(Tone.warning) }
                ForEach(Command.groups, id: \.title) { group in
                    Card(group.title) {
                        ForEach(group.commands, id: \.self) { c in
                            HStack(spacing: 12) {
                                AreaPicture(area: c.area)
                                Text(c.title).font(.system(size: 14, weight: .medium))
                                Spacer(minLength: 8)
                                OwnerShortcut(tool: tool, owner: .command(c), title: c.title, combo: tool.store.settings.shortcuts[c.rawValue])
                            }
                            .frame(minHeight: 36)
                        }
                    }
                }
                Button("Use the original shortcuts…") { askUsual = true }.buttonStyle(.chip)
            }
            .frame(maxWidth: 680).padding(.horizontal, 40).padding(.bottom, 40).frame(maxWidth: .infinity)
        }
        .confirmationDialog("Use the original shortcuts?", isPresented: $askUsual) {
            Button("Use the original shortcuts") { tool.usualShortcuts() }
        } message: { Text("This replaces the ones you chose on this page. A zone that uses one of the original shortcuts loses it.") }
    }
}

/// A small screen with the part a command uses filled in.
struct AreaPicture: View {
    let area: Area?
    var body: some View {
        let size = CGSize(width: 34, height: 22)
        ZStack(alignment: .topLeading) {
            RoundedRectangle(cornerRadius: 4).fill(.white.opacity(0.12))
            if let area {
                RoundedRectangle(cornerRadius: 3).fill(Palette.teal.bright)
                    .frame(width: max(2, area.width * size.width - 2), height: max(2, area.height * size.height - 2)).offset(x: area.x * size.width + 1, y: area.y * size.height + 1)
            }
        }
        .frame(width: size.width, height: size.height).accessibilityHidden(true)
    }
}
