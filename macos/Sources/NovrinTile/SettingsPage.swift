import AppKit
import NovrinKit
import NovrinUI
import SwiftUI
import TileCore

struct SettingsPage: View {
    let tool: TileTool
    @State private var atLogin = LoginItem.isOn
    @State private var loginProblem: String?

    private var store: TileStore { tool.store }
    private func setting<T>(_ path: WritableKeyPath<TileSettings, T>) -> Binding<T> {
        Binding { store.settings[keyPath: path] } set: { new in store.update { $0[keyPath: path] = new }; tool.refresh() }
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                PageHead("Settings").padding(.bottom, 8)
                Card("General") {
                    SettingRow("Space between windows", note: "Also at the edges of the screen.") {
                        NumberField("Space between windows", value: setting(\.gap), in: TileSettings.gaps, unit: "points")
                    }
                    SettingRow("Open at login", note: loginProblem ?? "Tile only works while it is running.") {
                        Toggle("Open at login", isOn: Binding(get: { atLogin }, set: setLogin)).toggleStyle(.switch).labelsHidden()
                    }
                }
                Card("Dragging windows") {
                    SettingRow("Snap at the edges of the screen", note: "Sides give halves, corners quarters, the top the whole screen, the bottom thirds.") {
                        Toggle("Snap at the edges of the screen", isOn: setting(\.edges)).toggleStyle(.switch).labelsHidden()
                    }
                    if store.settings.edges, tool.systemSnaps {
                        SettingRow("macOS is doing this now", note: "It has its own snapping at the edges. To use Tile's, switch off both “Drag windows to…” options under Windows in Desktop & Dock.") {
                            Button("Open Desktop & Dock") { SystemSnapping.openSettings() }.buttonStyle(.chip)
                        }
                    }
                    SettingRow("Show my zones while I hold ⇧", note: "Let go over a zone to put the window there.") {
                        Toggle("Show my zones while I hold Shift", isOn: setting(\.zones)).toggleStyle(.switch).labelsHidden()
                    }
                }
                Card("Permission") {
                    SettingRow("Accessibility", note: tool.allowed ? "Given. Tile uses it to find, move and resize windows, and to notice when you drag one." : "macOS needs you to allow Tile before it can move windows.") {
                        if tool.allowed { Image(systemName: "checkmark.circle.fill").foregroundStyle(Palette.teal.bright).accessibilityLabel("Given") } else { Button("Allow…") { tool.askPermission() }.buttonStyle(.chip) }
                    }
                }
            }
            .frame(maxWidth: 680).padding(.horizontal, 40).padding(.bottom, 40).frame(maxWidth: .infinity)
        }
        .onAppear { atLogin = LoginItem.isOn }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in atLogin = LoginItem.isOn }
    }

    private func setLogin(_ on: Bool) {
        loginProblem = nil
        do { try LoginItem.set(on) } catch { loginProblem = "macOS did not accept this: \(error.localizedDescription)" }
        if on, LoginItem.needsApproval { loginProblem = "Allow Novrin Tile in Login Items to finish."; LoginItem.openSettings() }
        atLogin = LoginItem.isOn
    }
}
