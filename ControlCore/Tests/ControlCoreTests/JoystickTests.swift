import XCTest
@testable import ControlCore

final class JoystickTests: XCTestCase {
    func testNeutralAndFourDirections() {
        XCTAssertNil(Joystick.direction(x: 0, y: 0))
        XCTAssertNil(Joystick.direction(x: 0.1, y: 0.1))
        XCTAssertNil(Joystick.direction(x: 0.2, y: 0))
        XCTAssertEqual(Joystick.direction(x: 0, y: -1), .forward)
        XCTAssertEqual(Joystick.direction(x: 0, y: 1), .backward)
        XCTAssertEqual(Joystick.direction(x: -1, y: 0), .left)
        XCTAssertEqual(Joystick.direction(x: 1, y: 0), .right)
        XCTAssertEqual(Joystick.direction(x: 0.8, y: -0.4), .right)
        XCTAssertEqual(Joystick.direction(x: 0.4, y: -0.8), .forward)
        XCTAssertEqual(Joystick.direction(x: 1, y: -1), .forward)
        XCTAssertNil(Joystick.direction(x: .nan, y: 1))
        XCTAssertNil(Joystick.direction(x: 1, y: .infinity))
    }

    func testTurboIsASeparateHeldSpeed() {
        XCTAssertEqual(Wire.speed(Joystick.normalSpeed), "V128\n")
        XCTAssertEqual(Wire.speed(Joystick.turboSpeed), "V255\n")
        XCTAssertGreaterThan(Joystick.turboSpeed, Joystick.normalSpeed)
    }

    func testJoystickUsesExistingMovementRefreshAndReleaseStop() {
        var session = DriveSession()
        let direction = Joystick.direction(x: 0, y: -1)!
        XCTAssertEqual(session.press(direction, now: 0), "F\n")
        XCTAssertNil(session.tick(now: 0.099))
        XCTAssertEqual(session.tick(now: 0.1), "F\n")
        XCTAssertEqual(session.cancel(), "S\n")
        XCTAssertNil(session.tick(now: 1))
    }
}
