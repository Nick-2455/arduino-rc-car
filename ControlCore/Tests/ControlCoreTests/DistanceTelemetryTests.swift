import XCTest
@testable import ControlCore

final class DistanceTelemetryTests: XCTestCase {
    func testCentimetersInvalidEchoAndFreshness() {
        var telemetry = DistanceTelemetry()
        XCTAssertEqual(telemetry.state(now: 0), .waiting)
        XCTAssertTrue(telemetry.receive("D100", now: 0))
        XCTAssertEqual(telemetry.state(now: 0.999), .centimeters(100))
        XCTAssertEqual(telemetry.state(now: 1), .stale)
        XCTAssertTrue(telemetry.receive("D-1", now: 2))
        XCTAssertEqual(telemetry.state(now: 2), .unavailable)
        XCTAssertTrue(telemetry.receive("D2", now: 3))
        XCTAssertEqual(telemetry.state(now: 3), .centimeters(2))
        XCTAssertTrue(telemetry.receive("D400", now: 4))
        XCTAssertEqual(telemetry.state(now: 4), .centimeters(400))
        telemetry.reset()
        XCTAssertEqual(telemetry.state(now: 10), .waiting)
    }

    func testMalformedLinesDoNotChangeReadingOrRenewFreshness() {
        var telemetry = DistanceTelemetry()
        XCTAssertTrue(telemetry.receive("D40", now: 0))
        for line in ["PONG", "D0", "D1", "D401", "D-2", "D+3", "D 3", "D3x", "D", "D0003", "D٣"] {
            XCTAssertFalse(telemetry.receive(line, now: 0.9), line)
            XCTAssertEqual(telemetry.state(now: 0.9), .centimeters(40), line)
        }
        XCTAssertEqual(telemetry.state(now: 1), .stale)
    }

    func testFragmentedAndCoalescedUARTNotifications() {
        var framer = LineFramer()
        var telemetry = DistanceTelemetry()
        XCTAssertEqual(framer.append(Array("D1".utf8)), [])
        let lines = framer.append(Array("23\nPONG\nD-1\r\nD45\n".utf8))
        XCTAssertEqual(lines, ["D123", "PONG", "D-1", "D45"])
        XCTAssertEqual(lines.map { telemetry.receive($0, now: 0) }, [true, false, true, true])
        XCTAssertEqual(telemetry.state(now: 0), .centimeters(45))
    }
}
