# Novrin Tile

Puts windows into halves, thirds, quarters and your own zones on the Mac. macOS 14 or later. It lives in the menu bar.

- **Shortcuts**: ⌃⌥ with the arrows for halves, U I J K for quarters, D F G for thirds, E and T for two thirds, ↩ to fill the screen, C to centre, ⌫ to put a window back where it was. ⌃⌥⌘ with ← or → moves it to another screen. Every shortcut can be changed or removed. macOS does not always say when another app uses the same keys; Tile then takes them over while it runs, so use one window app at a time.
- **Zones**: draw your own places on a picture of the screen. Hold ⇧ while dragging a window and let go over a zone, or give the zone a shortcut.
- **Edges**: drag a window to a side for half the screen, a corner for a quarter, the top for all of it, the bottom for a third. macOS 15 and later have their own snapping there; while it is on, Tile leaves the edges to it. It is switched off in Desktop & Dock.
- **Space** between windows, if you like some.

Some windows have a smallest or a fixed size. Tile keeps those on the screen, against the edges you asked for. Windows in full screen are left alone.

## Permission and privacy

- Tile needs **Accessibility**, which macOS asks of any app that moves other apps' windows. That permission would also allow more than Tile does: it reads where windows are, how large, which app they belong to and whether they are in full screen. It never reads what is in them. In apps that slide their windows for assistive software, it switches that off for the moment of the move.
- While dragging is on, it follows the left mouse button, the pointer and the modifier keys (macOS reports ⇧ together with ⌘, ⌥ and ⌃). It sees no other keys, and nothing is recorded.
- It never goes online. Settings and zones are in `~/Library/Application Support/Novrin Tile`.
- With VoiceOver on, Tile leaves shortcuts with ⌃⌥ to VoiceOver.

The app is not signed with an Apple developer certificate yet, so macOS may ask for the permission again after an update.

## Build

- `macos/Sources/TileCore`: places, zones, dragging and going back, without the user interface.
- `macos/Sources/NovrinTile`: the app. It uses [novrin-kit](https://github.com/efunnuga-bamidele/novrin-kit), which must be in the folder next to this one.

```bash
cd macos && swift test
```

```bash
../novrin-kit/scripts/package-app.sh macos
```

A debug build keeps its data in the folder named by `NOVRIN_DATA`. `NOVRIN_SECTION` picks the page, and `NOVRIN_SNAPSHOT=out.png` draws the window, or with `NOVRIN_PREVIEW=1` the drop preview, to a file and quits.
