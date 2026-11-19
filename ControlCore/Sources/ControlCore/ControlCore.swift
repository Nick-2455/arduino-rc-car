import Foundation

public enum Direction: String, CaseIterable, Sendable {
    case forward = "F", backward = "B", left = "L", right = "R"
    public var command: String { rawValue + "\n" }
}

public enum Wire {
    public static func speed(_ percent: Double) -> String {
        "V\(Int((min(100, max(0, percent)) * 255 / 100).rounded()))\n"
    }
}

public enum BLEWriteMode: Sendable, Equatable {
    case withResponse
    case withoutResponse
}

/// Coalesces control writes while Core Bluetooth applies backpressure.
/// STOP discards queued movement and diagnostics, but retains the latest speed.
public struct BLEWriteQueue {
    private let diagnosticCapacity: Int
    private var pendingStop = false
    private var pendingSpeed: String?
    private var pendingMovement: String?
    private var diagnostics: [String] = []
    private var waitingForResponse = false

    public init(diagnosticCapacity: Int = 8) {
        self.diagnosticCapacity = max(0, diagnosticCapacity)
    }

    public mutating func enqueue(_ command: String) {
        if command == "S\n" {
            pendingStop = true
            pendingMovement = nil
            diagnostics.removeAll(keepingCapacity: true)
        } else if command.hasPrefix("V") {
            pendingSpeed = command
        } else if Direction(rawValue: String(command.prefix(1))) != nil {
            pendingMovement = command
        } else if diagnosticCapacity > 0 {
            if diagnostics.count == diagnosticCapacity { diagnostics.removeFirst() }
            diagnostics.append(command)
        }
    }

    /// Returns one packet only when the selected Core Bluetooth write path is writable.
    public mutating func next(mode: BLEWriteMode, canSendWithoutResponse: Bool) -> String? {
        switch mode {
        case .withResponse:
            guard !waitingForResponse else { return nil }
        case .withoutResponse:
            guard canSendWithoutResponse else { return nil }
        }

        let command: String?
        if pendingStop {
            pendingStop = false
            command = "S\n"
        } else if let speed = pendingSpeed {
            pendingSpeed = nil
            command = speed
        } else if let movement = pendingMovement {
            pendingMovement = nil
            command = movement
        } else if !diagnostics.isEmpty {
            command = diagnostics.removeFirst()
        } else {
            command = nil
        }
        if command != nil, mode == .withResponse { waitingForResponse = true }
        return command
    }

    public mutating func didWriteWithResponse() {
        waitingForResponse = false
    }

    public mutating func clear() {
        pendingStop = false
        pendingSpeed = nil
        pendingMovement = nil
        diagnostics.removeAll(keepingCapacity: true)
        waitingForResponse = false
    }
}

/// Serializes one peripheral's connection lifecycle so terminal callbacks from a
/// cancelled attempt cannot tear down a later attempt for the same identifier.
public struct BLEConnectionLifecycle {
    public enum Phase: Equatable {
        case idle
        case connecting(UUID)
        case connected(UUID)
        case cancelling(UUID)
    }

    public private(set) var phase: Phase = .idle
    public init() {}

    public var canStartConnection: Bool {
        if case .idle = phase { return true }
        return false
    }

    public mutating func beginConnect(_ identifier: UUID) -> Bool {
        guard canStartConnection else { return false }
        phase = .connecting(identifier)
        return true
    }

    public mutating func didConnect(_ identifier: UUID) -> Bool {
        guard case .connecting(let activeID) = phase, activeID == identifier else { return false }
        phase = .connected(identifier)
        return true
    }

    /// Starts cancellation but retains the identifier until Core Bluetooth reports
    /// either terminal delegate callback.
    public mutating func beginCancellation() -> UUID? {
        switch phase {
        case .connecting(let identifier), .connected(let identifier):
            phase = .cancelling(identifier)
            return identifier
        case .idle, .cancelling:
            return nil
        }
    }

    /// A disconnect is terminal only for a live connection or the cancellation it
    /// completes. It must not consume a stale disconnect while a new attempt connects.
    public mutating func didDisconnect(_ identifier: UUID) -> Bool {
        switch phase {
        case .connected(let activeID) where activeID == identifier,
             .cancelling(let activeID) where activeID == identifier:
            phase = .idle
            return true
        case .idle, .connecting(_), .connected(_), .cancelling(_):
            return false
        }
    }

    public mutating func didFailToConnect(_ identifier: UUID) -> Bool {
        switch phase {
        case .connecting(let activeID) where activeID == identifier,
             .cancelling(let activeID) where activeID == identifier:
            phase = .idle
            return true
        case .idle, .connecting(_), .connected(_), .cancelling(_):
            return false
        }
    }

    public func isActive(_ identifier: UUID) -> Bool {
        switch phase {
        case .connecting(let activeID), .connected(let activeID):
            return activeID == identifier
        case .idle, .cancelling(_):
            return false
        }
    }
}

/// Pure state machine: callers own readiness, scheduling and transport failures.
public struct DriveSession {
    public private(set) var active: Direction?
    private var lastSent: TimeInterval = 0
    public init() {}

    public mutating func press(_ direction: Direction, now: TimeInterval) -> String {
        active = direction
        lastSent = now
        return direction.command
    }

    public mutating func tick(now: TimeInterval) -> String? {
        guard let active, now - lastSent >= 0.1 - 0.000001 else { return nil }
        lastSent = now
        return active.command
    }

    public mutating func release(_ direction: Direction) -> String? {
        guard active == direction else { return nil }
        return cancel()
    }

    public mutating func cancel() -> String {
        active = nil
        return "S\n"
    }
}

/// BLE packets are not lines. Discard oversized frames through the next LF.
public struct LineFramer {
    private var buffer: [UInt8] = []
    private var dropping = false
    public init() {}
    public mutating func append(_ bytes: [UInt8]) -> [String] {
        var lines: [String] = []
        for byte in bytes {
            if byte == 10 {
                if !dropping {
                    lines.append(String(decoding: buffer.filter { $0 != 13 }, as: UTF8.self))
                }
                buffer.removeAll(keepingCapacity: true)
                dropping = false
            } else if !dropping {
                if buffer.count < 256 { buffer.append(byte) } else {
                    buffer.removeAll(keepingCapacity: true)
                    dropping = true
                }
            }
        }
        return lines
    }
}

/// Four-direction joystick; screen coordinates increase downwards.
public enum Joystick {
    public static let normalSpeed = 50.0
    public static let turboSpeed = 100.0

    public static func direction(x horizontal: Double, y vertical: Double) -> Direction? {
        guard horizontal.isFinite, vertical.isFinite, hypot(horizontal, vertical) > 0.2 else { return nil }
        if abs(horizontal) > abs(vertical) { return horizontal > 0 ? .right : .left }
        return vertical > 0 ? .backward : .forward
    }
}

/// Stateful dead zone and axis hysteresis for a thumb-operated four-way stick.
public struct JoystickFilter {
    public private(set) var direction: Direction?
    public init() {}

    public mutating func reset() { direction = nil }

    public mutating func update(x horizontal: Double, y vertical: Double) -> Direction? {
        guard horizontal.isFinite, vertical.isFinite else { reset(); return nil }
        let horizontal = min(1, max(-1, horizontal))
        let vertical = min(1, max(-1, vertical))
        let distance = hypot(horizontal, vertical)
        let deadZone = direction == nil ? 0.2 : 0.14
        guard distance > deadZone else { reset(); return nil }
        let candidate: Direction = abs(horizontal) > abs(vertical)
            ? (horizontal > 0 ? .right : .left)
            : (vertical > 0 ? .backward : .forward)
        if let current = direction {
            let currentHorizontal = current == .left || current == .right
            let nextHorizontal = candidate == .left || candidate == .right
            if currentHorizontal != nextHorizontal, abs(abs(horizontal) - abs(vertical)) < 0.15 {
                return current
            }
        }
        direction = candidate
        return candidate
    }
}

public enum DistanceStatus: Equatable {
    case waiting, unavailable, stale
    case centimeters(Int)
}

/// Sensor telemetry, independent of motor commands and their watchdog.
public struct DistanceTelemetry {
    private var centimeters: Int?
    private var receivedAt: TimeInterval?
    public init() {}
    public mutating func reset() { centimeters = nil; receivedAt = nil }

    @discardableResult
    public mutating func receive(_ line: String, now: TimeInterval) -> Bool {
        guard now.isFinite else { return false }
        if line == "D-1" { centimeters = nil; receivedAt = now; return true }
        guard line.first == "D" else { return false }
        let digits = line.dropFirst()
        guard (1...3).contains(digits.count),
              digits.utf8.allSatisfy({ (48...57).contains($0) }),
              let value = Int(digits), (2...400).contains(value) else { return false }
        centimeters = value
        receivedAt = now
        return true
    }

    public func state(now: TimeInterval) -> DistanceStatus {
        guard let receivedAt else { return .waiting }
        guard now.isFinite, now - receivedAt < 1 else { return .stale }
        return centimeters.map(DistanceStatus.centimeters) ?? .unavailable
    }
}
