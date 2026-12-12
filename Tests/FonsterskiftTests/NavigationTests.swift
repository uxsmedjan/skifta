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
}
