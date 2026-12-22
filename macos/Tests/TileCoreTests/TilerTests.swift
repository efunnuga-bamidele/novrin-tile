import Foundation
import Testing
@testable import TileCore

/// Behaves as windows on a Mac do: a size is cut to the smallest one and to the room on the screen the window is on.
final class FakeWindow: MovableWindow {
    var frame: CGRect?
    var isFullScreen = false, canMove = true
    var smallest = CGSize(width: 100, height: 80), fixed = false
    let screens: [Screen]
    init(_ frame: CGRect?, _ screens: [Screen]) { self.frame = frame; self.screens = screens }
    func setPosition(_ p: CGPoint) { frame?.origin = p }
    func setSize(_ s: CGSize) {
        guard let f = frame, !fixed, let i = Screen.index(of: f, in: screens) else { return }
        frame?.size = CGSize(width: max(smallest.width, min(s.width, screens[i].visible.width)), height: max(smallest.height, min(s.height, screens[i].visible.height)))
    }
    static func == (a: FakeWindow, b: FakeWindow) -> Bool { a === b }
    func hash(into h: inout Hasher) { h.combine(ObjectIdentifier(self)) }
}

@Suite struct TilerTests {
    let start = CGRect(x: 200, y: 150, width: 700, height: 500)

    @Test func snapsAndGoesBack() {
        let w = FakeWindow(start, [laptop])
        var t = Tiler<FakeWindow>()
        #expect(t.move(w, .init(.leftHalf), screens: [laptop], gap: 0) == nil && w.frame == CGRect(x: 0, y: 33, width: 864, height: 994))
        #expect(t.move(w, .init(.topRight), screens: [laptop], gap: 0) == nil && w.frame?.minX == 864)
        #expect(t.move(w, .init(.centre), screens: [laptop], gap: 0) == nil)
        #expect(t.move(w, .init(.restore), screens: [laptop], gap: 0) == nil && w.frame == start)
        #expect(t.move(w, .init(.restore), screens: [laptop], gap: 0) == .nothingToRestore)
    }

    @Test func aWindowMovedByHandGoesBackThere() {
        let w = FakeWindow(start, [laptop])
        var t = Tiler<FakeWindow>()
        _ = t.move(w, .init(.leftHalf), screens: [laptop], gap: 0)
        let byHand = CGRect(x: 500, y: 300, width: 640, height: 480)
        w.frame = byHand
        #expect(t.move(w, .init(.restore), screens: [laptop], gap: 0) == .nothingToRestore && w.frame == byHand)
        _ = t.move(w, .init(.fill), screens: [laptop], gap: 0)
        _ = t.move(w, .init(.restore), screens: [laptop], gap: 0)
        #expect(w.frame == byHand)
    }

    @Test func aDragGoesBackToWhereItBegan() throws {
        let w = FakeWindow(start, [laptop])
        var t = Tiler<FakeWindow>()
        w.frame = start.offsetBy(dx: -200, dy: 40)
        let drop = try #require(Drag.edge(at: CGPoint(x: 0, y: 500), in: [laptop]))
        #expect(t.move(w, .drop(drop), screens: [laptop], gap: 0, before: start) == nil && w.frame?.width == 864)
        // Dragged from one place to another: still back to the first
        let there = w.frame
        w.frame = there?.offsetBy(dx: 300, dy: 0)
        let right = try #require(Drag.edge(at: CGPoint(x: 1727, y: 500), in: [laptop]))
        _ = t.move(w, .drop(right), screens: [laptop], gap: 0, before: there)
        #expect(w.frame?.minX == 864)
        _ = t.move(w, .init(.restore), screens: [laptop], gap: 0)
        #expect(w.frame == start)
    }

    @Test func windowsThatStayLargeStayOnTheScreen() {
        let w = FakeWindow(start, [laptop])
        w.smallest = CGSize(width: 1000, height: 700)
        var t = Tiler<FakeWindow>()
        _ = t.move(w, .init(.bottomRight), screens: [laptop], gap: 10)
        #expect(w.frame == CGRect(x: 718, y: 317, width: 1000, height: 700))
        _ = t.move(w, .init(.topLeft), screens: [laptop], gap: 10)
        #expect(w.frame?.origin == CGPoint(x: 10, y: 43))
        _ = t.move(w, .init(.centreThird), screens: [laptop], gap: 0)
        #expect(w.frame.map(laptop.visible.contains) == true)
        w.smallest = CGSize(width: 4000, height: 100)            // cannot fit: its left side shows
        _ = t.move(w, .init(.rightHalf), screens: [laptop], gap: 0)
        #expect(w.frame?.minX == 0)
    }

    @Test func aFixedSizeIsCentredWhenFilling() {
        let w = FakeWindow(CGRect(x: 0, y: 40, width: 400, height: 300), [laptop])
        w.fixed = true
        var t = Tiler<FakeWindow>()
        _ = t.move(w, .init(.fill), screens: [laptop], gap: 0)
        #expect(w.frame == CGRect(x: 664, y: 380, width: 400, height: 300))
    }

    @Test func toALargerScreenAndBack() {
        let all = [laptop, left]
        let w = FakeWindow(start, all)
        var t = Tiler<FakeWindow>()
        _ = t.move(w, .init(.fill), screens: all, gap: 0)
        #expect(t.move(w, .init(.nextScreen), screens: all, gap: 0) == nil && w.frame == left.visible)      // around from the last to the first
        #expect(t.move(w, .init(.previousScreen), screens: all, gap: 0) == nil && w.frame == laptop.visible)
        _ = t.move(w, .init(.restore), screens: all, gap: 0)
        #expect(w.frame == start)
        // Not snapped: it keeps its size and its place in proportion
        w.frame = CGRect(x: 1028, y: 33, width: 700, height: 500)
        _ = t.move(w, .init(.nextScreen), screens: all, gap: 0)
        #expect(w.frame == CGRect(x: -700, y: 100, width: 700, height: 500))
    }

    @Test func aDropOnAnotherScreenLandsThere() throws {
        let w = FakeWindow(start, [laptop, left])
        var t = Tiler<FakeWindow>()
        _ = t.move(w, .drop(try #require(Drag.edge(at: CGPoint(x: -1000, y: 100), in: [laptop, left]))), screens: [laptop, left], gap: 0)
        #expect(w.frame == left.visible)
    }

    @Test func comesBackWhenItsScreenIsGone() {
        let w = FakeWindow(CGRect(x: -1500, y: 300, width: 600, height: 400), [laptop, left])
        var t = Tiler<FakeWindow>()
        _ = t.move(w, .init(.leftHalf), screens: [laptop, left], gap: 0)
        _ = t.move(w, .init(.nextScreen), screens: [laptop, left], gap: 0)
        _ = t.move(w, .init(.restore), screens: [laptop], gap: 0)
        #expect(w.frame == CGRect(x: 0, y: 300, width: 600, height: 400))
    }

    @Test func refusals() {
        var t = Tiler<FakeWindow>()
        let w = FakeWindow(start, [laptop])
        #expect(t.move(w, .init(.nextScreen), screens: [laptop], gap: 0) == .oneScreen)
        w.canMove = false
        #expect(t.move(w, .init(.fill), screens: [laptop], gap: 0) == .fixed)
        w.isFullScreen = true
        #expect(t.move(w, .init(.fill), screens: [laptop], gap: 0) == .fullScreen && w.frame == start)
        w.frame = nil
        #expect(t.move(w, .init(.fill), screens: [laptop], gap: 0) == .noWindow)
    }

    @Test func forgetsTheOldestWindows() {
        var t = Tiler<FakeWindow>()
        let all = (0...Tiler<FakeWindow>.limit).map { _ in FakeWindow(start, [laptop]) }
        for w in all { _ = t.move(w, .init(.fill), screens: [laptop], gap: 0) }
        #expect(t.move(all[0], .init(.restore), screens: [laptop], gap: 0) == .nothingToRestore)
        #expect(t.move(all[1], .init(.restore), screens: [laptop], gap: 0) == nil)
    }
}
