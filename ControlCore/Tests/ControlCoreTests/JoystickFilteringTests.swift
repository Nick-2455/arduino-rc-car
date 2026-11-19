import XCTest
@testable import ControlCore

final class JoystickFilteringTests: XCTestCase {
    func testDiagonalJitterKeepsDirectionUntilIntentionalTurn() {
        var input = JoystickFilter()
        XCTAssertEqual(input.update(x: 0.8, y: -0.4), .right)
        XCTAssertEqual(input.update(x: 0.6, y: -0.61), .right)
        XCTAssertEqual(input.update(x: 0.61, y: -0.6), .right)
        XCTAssertEqual(input.update(x: 0.4, y: -0.8), .forward)
        XCTAssertEqual(input.update(x: 0.61, y: -0.6), .forward)
        XCTAssertEqual(input.update(x: -0.9, y: -0.2), .left)
    }

    func testNeutralHysteresisAndReleaseReset() {
        var input = JoystickFilter()
        XCTAssertNil(input.update(x: 0, y: -0.2))
        XCTAssertEqual(input.update(x: 0, y: -0.21), .forward)
        XCTAssertEqual(input.update(x: 0, y: -0.17), .forward)
        XCTAssertNil(input.update(x: 0, y: -0.14))
        XCTAssertNil(input.update(x: 0, y: -0.17))
        XCTAssertEqual(input.update(x: 0, y: 1), .backward)
        input.reset()
        XCTAssertNil(input.direction)
        XCTAssertNil(input.update(x: 0.17, y: 0))
    }

    func testInvalidInputStopsAndReversalStillWorks() {
        var input = JoystickFilter()
        XCTAssertEqual(input.update(x: 1, y: 0), .right)
        XCTAssertEqual(input.update(x: -1, y: 0), .left)
        XCTAssertNil(input.update(x: .nan, y: 1))
        XCTAssertNil(input.direction)
        XCTAssertEqual(input.update(x: 0, y: 1), .backward)
        XCTAssertNil(input.update(x: 1, y: .infinity))
    }
}
