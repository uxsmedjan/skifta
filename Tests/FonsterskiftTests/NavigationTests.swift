import XCTest
@testable import Fonsterskift

final class NavigationTests: XCTestCase {
    func testWrapAndReverse() {
        var c = Cycle()
        XCTAssertNil(c.index(count: 0))
        c.advance(reverse: true)
        XCTAssertEqual(c.index(count: 3), 2)
        c.advance(reverse: false)
        c.advance(reverse: false)
        XCTAssertEqual(c.index(count: 3), 1)
        XCTAssertEqual(c.index(count: 1), 0)
    }

    func testLongListKeepsSelectionVisible() {
        for count in 1...80 {
            for i in 0..<count {
                let range = Cycle.visibleRange(selected: i, count: count, capacity: 6)
                XCTAssertTrue(range.contains(i))
                XCTAssertEqual(range.count, min(6, count))
                XCTAssertTrue(range.lowerBound >= 0 && range.upperBound <= count)
            }
        }
    }

    func testSameAppAndDuplicateWindowTitlesStayDistinct() {
        let labels = RowText.labels([("Browser","Work"), ("Browser","Work"), ("Browser",""), ("Editor","Task")])
        XCTAssertEqual(labels, ["Work  ·  1", "Work  ·  2", "Browser", "Task"])
    }

    func testReleaseCommitsJustOnce() {
        var keys = KeySequence()
        XCTAssertEqual(keys.handle(.tab, down: true, command: true, shift: false), .advance(false))
        XCTAssertEqual(keys.handle(.modifier, down: false, command: true, shift: true), .pass)
        XCTAssertEqual(keys.handle(.tab, down: true, command: true, shift: true), .advance(true))
        XCTAssertEqual(keys.handle(.modifier, down: false, command: false, shift: false), .finish)
        XCTAssertEqual(keys.handle(.tab, down: false, command: false, shift: false), .swallow)
        XCTAssertEqual(keys.handle(.modifier, down: false, command: false, shift: false), .pass)
    }

    func testEscapeCancelsAndNoOtherKeyIsConsumed() {
        var keys = KeySequence()
        XCTAssertEqual(keys.handle(.tab, down: true, command: false, shift: false), .pass)
        XCTAssertEqual(keys.handle(.tab, down: true, command: true, shift: false, extraModifier: true), .pass)
        XCTAssertEqual(keys.handle(.tab, down: true, command: true, shift: false), .advance(false))
        XCTAssertEqual(keys.handle(.escape, down: true, command: true, shift: false), .cancel)
        XCTAssertEqual(keys.handle(.escape, down: false, command: true, shift: false), .swallow)
        XCTAssertEqual(keys.handle(.modifier, down: false, command: false, shift: false), .pass)
        XCTAssertEqual(keys.handle(.other, down: true, command: true, shift: false), .pass)
    }

    func testQuitAndCloseActOncePerPressAndKeepCycling() {
        for (key, response) in [(KeySequence.Key.quit, KeySequence.Response.quit), (.close, .close)] {
            var keys = KeySequence()
            XCTAssertEqual(keys.handle(key, down: true, command: true, shift: false), .pass)
            XCTAssertEqual(keys.handle(.tab, down: true, command: true, shift: false), .advance(false))
            XCTAssertEqual(keys.handle(key, down: true, command: true, shift: true), response)
            XCTAssertEqual(keys.handle(key, down: true, command: true, shift: true), .swallow)
            XCTAssertEqual(keys.handle(key, down: false, command: true, shift: true), .swallow)
            XCTAssertEqual(keys.handle(key, down: true, command: true, shift: false), response)
            XCTAssertEqual(keys.handle(.modifier, down: false, command: false, shift: false), .finish)
            XCTAssertEqual(keys.handle(key, down: true, command: false, shift: false), .swallow)
            XCTAssertEqual(keys.handle(key, down: false, command: false, shift: false), .swallow)
            XCTAssertEqual(keys.handle(key, down: true, command: true, shift: false), .pass)
        }
    }

    func testRemovedRowsKeepSelection() {
        func selection(_ start: Int, _ kept: [Bool]) -> Int? {
            var c = Cycle()
            for _ in 0..<abs(start) { c.advance(reverse: start < 0) }
            c.retain(kept)
            return c.index(count: kept.filter { $0 }.count)
        }
        XCTAssertEqual(selection(2, [false, true, true]), 1)
        XCTAssertEqual(selection(1, [true, false, true]), 1)
        XCTAssertEqual(selection(-1, [true, true, false]), 1)
        XCTAssertEqual(selection(4, [true, true, false]), 1)
        XCTAssertNil(selection(0, [false]))
    }
}
