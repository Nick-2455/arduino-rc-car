import XCTest
@testable import ControlCore

final class ControlCoreTests: XCTestCase {
    func testWireCommands() {
        XCTAssertEqual(Direction.allCases.map { $0.command }, ["F\n", "B\n", "L\n", "R\n"])
        XCTAssertEqual(Wire.speed(0), "V0\n")
        XCTAssertEqual(Wire.speed(100), "V255\n")
        XCTAssertEqual(Wire.speed(50), "V128\n")
    }

    func testHoldRepeatReleaseAndCancellation() {
        var session = DriveSession()
        XCTAssertEqual(session.press(.forward, now: 0), "F\n")
        XCTAssertNil(session.tick(now: 0.099))
        XCTAssertEqual(session.tick(now: 0.100), "F\n")
        XCTAssertEqual(session.release(.forward), "S\n")
        XCTAssertNil(session.tick(now: 1))
        XCTAssertEqual(session.press(.left, now: 2), "L\n")
        XCTAssertEqual(session.cancel(), "S\n")
        XCTAssertNil(session.tick(now: 3))
    }

    func testOldReleaseCannotStopNewPress() {
        var session = DriveSession()
        _ = session.press(.forward, now: 0)
        _ = session.press(.right, now: 0.01)
        XCTAssertNil(session.release(.forward))
        XCTAssertEqual(session.tick(now: 0.11), "R\n")
        XCTAssertEqual(session.release(.right), "S\n")
    }

    func testFragmentedAndCoalescedReceiveWithBound() {
        var framer = LineFramer()
        XCTAssertEqual(framer.append(Array("PO".utf8)), [])
        XCTAssertEqual(framer.append(Array("NG\nOK S\r\n".utf8)), ["PONG", "OK S"])
        XCTAssertEqual(framer.append(Array(repeating: 65, count: 300)), [])
        XCTAssertEqual(framer.append(Array("PONG\nPONG\n".utf8)), ["PONG"])
    }

    // This exercises the same queue API that CarModel drains from Core Bluetooth callbacks.
    func testWriteQueuePreservesDiagnosticUntilWithoutResponseBackpressureClears() {
        var queue = BLEWriteQueue(diagnosticCapacity: 2)
        queue.enqueue("P\n")

        XCTAssertNil(queue.next(mode: .withoutResponse, canSendWithoutResponse: false))
        XCTAssertEqual(queue.next(mode: .withoutResponse, canSendWithoutResponse: true), "P\n")
    }

    func testWriteQueueStopsBeforeStaleMovementAndDiagnostics() {
        var queue = BLEWriteQueue(diagnosticCapacity: 2)
        queue.enqueue("P\n")
        queue.enqueue("F\n")
        queue.enqueue("V128\n")
        queue.enqueue("S\n")

        XCTAssertEqual(queue.next(mode: .withoutResponse, canSendWithoutResponse: true), "S\n")
        XCTAssertEqual(queue.next(mode: .withoutResponse, canSendWithoutResponse: true), "V128\n")
        XCTAssertNil(queue.next(mode: .withoutResponse, canSendWithoutResponse: true))
    }

    func testWriteQueueDrainsAfterWithResponseAcknowledgement() {
        var queue = BLEWriteQueue(diagnosticCapacity: 2)
        queue.enqueue("P\n")
        queue.enqueue("V64\n")

        XCTAssertEqual(queue.next(mode: .withResponse, canSendWithoutResponse: false), "V64\n")
        XCTAssertNil(queue.next(mode: .withResponse, canSendWithoutResponse: true))
        queue.didWriteWithResponse()
        XCTAssertEqual(queue.next(mode: .withResponse, canSendWithoutResponse: false), "P\n")
    }

    func testLifecycleIgnoresWrongConnectCallback() {
        let expectedID = UUID()
        let callbackID = UUID()
        var lifecycle = BLEConnectionLifecycle()

        XCTAssertTrue(lifecycle.beginConnect(expectedID))
        XCTAssertFalse(lifecycle.didConnect(callbackID))
        XCTAssertEqual(lifecycle.phase, .connecting(expectedID))
        XCTAssertTrue(lifecycle.didConnect(expectedID))
        XCTAssertEqual(lifecycle.phase, .connected(expectedID))
    }

    func testLifecycleWaitsForCancellationTerminalBeforeSamePeripheralReconnect() {
        let id = UUID()
        var lifecycle = BLEConnectionLifecycle()

        XCTAssertTrue(lifecycle.beginConnect(id))
        XCTAssertTrue(lifecycle.didConnect(id))
        XCTAssertEqual(lifecycle.beginCancellation(), id)
        XCTAssertFalse(lifecycle.beginConnect(id))
        XCTAssertTrue(lifecycle.didDisconnect(id))
        XCTAssertTrue(lifecycle.beginConnect(id))
        XCTAssertFalse(lifecycle.didDisconnect(id))
        XCTAssertEqual(lifecycle.phase, .connecting(id))
    }

    func testLifecycleAllowsFailedConnectionToResetCancellationGuard() {
        let id = UUID()
        var lifecycle = BLEConnectionLifecycle()

        XCTAssertTrue(lifecycle.beginConnect(id))
        XCTAssertEqual(lifecycle.beginCancellation(), id)
        XCTAssertTrue(lifecycle.didFailToConnect(id))
        XCTAssertEqual(lifecycle.phase, .idle)
        XCTAssertTrue(lifecycle.beginConnect(id))
    }
}
