import Foundation
import Testing
@testable import TileCore

let laptop = Screen(frame: CGRect(x: 0, y: 0, width: 1728, height: 1117), visible: CGRect(x: 0, y: 33, width: 1728, height: 994))
let left = Screen(frame: CGRect(x: -1920, y: 100, width: 1920, height: 1080), visible: CGRect(x: -1920, y: 100, width: 1920, height: 1080))

@Suite struct AreaTests {
    @Test func halvesMeetAndFillTheScreen() {
        let v = laptop.visible
        let l = Command.leftHalf.area!.frame(in: v), r = Command.rightHalf.area!.frame(in: v)
        #expect(l == CGRect(x: 0, y: 33, width: 864, height: 994) && r.minX == l.maxX && r.maxX == v.maxX)
        #expect(Command.fill.area!.frame(in: v) == v)
    }

    /// Odd sizes and any gap: neighbours are exactly the gap apart, and the outside edges too.
    @Test(arguments: [0.0, 1, 7, 8, 13, 60]) func neighboursKeepTheGap(gap: Double) {
        for width in [1727.0, 1728, 2559, 3441] {
            for screen in [CGRect(x: 0, y: 25, width: width, height: 1001), CGRect(x: -width, y: -333, width: width, height: 777)] {
                let thirds = [Command.leftThird, .centreThird, .rightThird].map { $0.area!.frame(in: screen, gap: gap) }
                #expect(thirds[0].minX == screen.minX + gap && thirds[2].maxX == screen.maxX - gap)
                #expect(thirds[1].minX - thirds[0].maxX == gap && thirds[2].minX - thirds[1].maxX == gap)
                #expect(thirds.allSatisfy { $0.minY == screen.minY + gap && $0.maxY == screen.maxY - gap && $0 == $0.integral })
                #expect(Command.leftTwoThirds.area!.frame(in: screen, gap: gap).maxX == thirds[1].maxX)
                let top = Command.topLeft.area!.frame(in: screen, gap: gap), bottom = Command.bottomLeft.area!.frame(in: screen, gap: gap)
                #expect(Double(bottom.minY - top.maxY) == gap)
            }
        }
    }

    @Test func everyCommandHasAPlaceInTheList() {
        #expect(Command.groups.flatMap(\.commands) == Command.allCases)
        let combos = Command.allCases.map(\.usualShortcut)
        #expect(combos.allSatisfy { c in c.isUsable && combos.filter { $0 == c }.count == 1 })
    }

    @Test func screensAreMeasuredFromTheTop() {
        let cocoa = CGRect(x: 0, y: 90, width: 1728, height: 994)
        #expect(Screen.flip(cocoa, mainHeight: 1117) == laptop.visible)
        #expect(Screen.flip(laptop.visible, mainHeight: 1117) == cocoa)
    }

    @Test func aWindowBelongsToTheScreenThatShowsMost() {
        #expect(Screen.index(of: CGRect(x: -100, y: 200, width: 400, height: 300), in: [laptop, left]) == 0)
        #expect(Screen.index(of: CGRect(x: -300, y: 200, width: 400, height: 300), in: [laptop, left]) == 1)
        #expect(Screen.index(of: CGRect(x: -5000, y: 200, width: 400, height: 300), in: [laptop, left]) == 1)
        #expect(Screen.index(of: .zero, in: []) == nil)
    }
}

@Suite struct DragTests {
    @Test(arguments: [
        (CGPoint(x: 0, y: 500), "Left half"), (CGPoint(x: 1727.9, y: 500), "Right half"), (CGPoint(x: 800, y: 0), "Fill the screen"),
        (CGPoint(x: 0, y: 20), "Top left"), (CGPoint(x: 60, y: 0), "Top left"), (CGPoint(x: 1728, y: 1100), "Bottom right"),
        (CGPoint(x: 1700, y: 0), "Top right"), (CGPoint(x: 0, y: 1050), "Bottom left"),
        (CGPoint(x: 300, y: 1117), "Left third"), (CGPoint(x: 864, y: 1116), "Centre third"), (CGPoint(x: 1500, y: 1116), "Right third"),
    ]) func edges(p: CGPoint, title: String) {
        #expect(Drag.edge(at: p, in: [laptop])?.title == title)
    }

    @Test func nothingAwayFromTheEdges() {
        #expect(Drag.edge(at: CGPoint(x: 30, y: 30), in: [laptop]) == nil && Drag.edge(at: CGPoint(x: 9000, y: 30), in: [laptop]) == nil)
        #expect(Drag.edge(at: CGPoint(x: -1919, y: 600), in: [laptop, left])?.screen == left)
    }

    @Test func pullingAnEdgeIsNotAMove() {
        let a = CGRect(x: 100, y: 100, width: 500, height: 400)
        #expect(!Drag.isMove(from: a, to: a) && Drag.isMove(from: a, to: a.offsetBy(dx: 3, dy: 0)))
        #expect(!Drag.isMove(from: a, to: CGRect(x: 80, y: 100, width: 520, height: 400)))          // left edge
        #expect(!Drag.isMove(from: a, to: CGRect(x: 80, y: 70, width: 520, height: 430)))           // top left corner
        #expect(!Drag.isMove(from: a, to: CGRect(x: 100, y: 100, width: 600, height: 400)))         // right edge
        #expect(Drag.isMove(from: a, to: CGRect(x: 180, y: 140, width: 300, height: 200)))          // macOS gives a tiled window its old size back
    }

    @Test func pullingWithOptionIsNotAMove() {
        let a = CGRect(x: 600, y: 200, width: 500, height: 400)
        #expect(!Drag.isMove(from: a, to: CGRect(x: 0, y: 200, width: 1700, height: 400)))
        #expect(!Drag.isMove(from: a, to: CGRect(x: 500, y: 150, width: 700, height: 500)))
        // The top stopped at the menu bar while the bottom went on, as measured on a real window
        #expect(!Drag.isMove(from: CGRect(x: 600, y: 168, width: 500, height: 432), to: CGRect(x: 600, y: 33, width: 500, height: 967)))
        #expect(!Drag.isMove(from: CGRect(x: 600, y: 168, width: 500, height: 432), to: CGRect(x: 500, y: 33, width: 700, height: 967)))
    }

    /// As listed on a Mac with macOS 27: the menu bar, the Dock's invisible window over everything, then the apps.
    @Test func findsTheWindowUnderTheDocksInvisibleOne() {
        func w(_ id: UInt32, _ layer: Int, _ frame: CGRect, app: Int32 = 5, alpha: Double = 1) -> ListedWindow { ListedWindow(id: id, app: app, layer: layer, alpha: alpha, frame: frame) }
        let palette = w(3, 3, CGRect(x: 100, y: 100, width: 50, height: 50))
        let list = [w(1, 24, CGRect(x: 0, y: 0, width: 1728, height: 33)), w(2, 20, laptop.frame), palette, w(4, 0, laptop.frame, alpha: 0),
                    w(5, 0, CGRect(x: 80, y: 80, width: 600, height: 400)), w(6, 0, CGRect(x: 300, y: 300, width: 900, height: 600), app: 9)]
        func at(_ x: Double, _ y: Double, own: Int32 = 1) -> UInt32? { Drag.window(at: CGPoint(x: x, y: y), in: list, screens: [laptop], own: own)?.id }
        #expect(at(400, 90) == 5 && at(1000, 310) == 6 && at(400, 350) == 5)
        #expect(at(110, 110) == nil && at(500, 10) == nil && at(1700, 1000) == nil)
        #expect(at(400, 90, own: 5) == nil && at(400, 350, own: 5) == nil)              // Tile's own window hides the one behind
    }

    @Test func nearTheEdge() {
        #expect(Drag.isNearEdge(CGPoint(x: 0, y: 500), in: [laptop]) && Drag.isNearEdge(CGPoint(x: 900, y: 1110), in: [laptop]))
        #expect(!Drag.isNearEdge(CGPoint(x: 40, y: 500), in: [laptop]))
    }

    @Test func theSmallestZoneWins() {
        let big = Zone(name: "Big", left: 0, top: 0, width: 12, height: 12), small = Zone(name: "Small", left: 6, top: 6, width: 3, height: 3)
        let v = laptop.visible
        func at(_ x: Double, _ y: Double) -> String? { Drag.zone(at: CGPoint(x: v.minX + x * v.width, y: v.minY + y * v.height), in: [laptop], zones: [small, big])?.title }
        #expect(at(0.6, 0.6) == "Small" && at(0.1, 0.1) == "Big" && at(0.5, 0.5) == "Small" && at(0.75, 0.6) == "Big")
        #expect(at(0.5, -0.01) == nil)                      // on the menu bar
        #expect(Drag.zone(at: CGPoint(x: 5, y: 500), in: [laptop], zones: []) == nil)
    }
}
