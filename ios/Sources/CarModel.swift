import Foundation
import SwiftUI
import Combine
import CoreBluetooth
import ControlCore

struct ConsoleLine: Identifiable {
    let id = UUID()
    let text: String
}

struct NearbyCar: Identifiable {
    let peripheral: CBPeripheral
    var name: String
    var rssi: Int
    var id: UUID { peripheral.identifier }
}

struct Endpoint: Identifiable {
    let characteristic: CBCharacteristic
    var id: String { "\(characteristic.service?.uuid.uuidString ?? "?")/\(characteristic.uuid.uuidString)" }
    var writable: Bool {
        !characteristic.properties.intersection([.write, .writeWithoutResponse]).isEmpty
    }
    var receivable: Bool {
        !characteristic.properties.intersection([.notify, .indicate]).isEmpty
    }
    var label: String { "\(id) [\(characteristic.properties.rawValue)]" }
}

/// Core Bluetooth delegates and timers are confined to the main queue.
final class CarModel: NSObject, ObservableObject, CBCentralManagerDelegate, CBPeripheralDelegate {
    @Published private(set) var simulation = true
    @Published private(set) var status = "Simulation — no radio access"
    @Published private(set) var ready = true
    @Published private(set) var scanning = false
    @Published private(set) var devices: [NearbyCar] = []
    @Published private(set) var endpoints: [Endpoint] = []
    @Published private(set) var endpointSelectionAvailable = false
    @Published private(set) var subscriptionInFlight = false
    @Published private(set) var log: [ConsoleLine] = []
    @Published var txID = ""
    @Published var rxID = ""
    @Published var speed = Joystick.normalSpeed
    @Published private(set) var active: Direction?
    @Published private(set) var turbo = false
    @Published private(set) var inputEpoch = 0
    @Published private(set) var distanceStatus: DistanceStatus = .waiting

    private var central: CBCentralManager?
    /// Retained through cancellation so a terminal callback cannot target a new link.
    private var peripheral: CBPeripheral?
    private var tx: CBCharacteristic?
    private var rx: CBCharacteristic?
    private var pendingServices = 0
    private var lifecycle = BLEConnectionLifecycle()
    private var transport = BLEWriteQueue()
    private var session = DriveSession()
    private var joystickInput = JoystickFilter()
    private var framer = LineFramer()
    private var distanceTelemetry = DistanceTelemetry()
    private var timer: Timer?
    private var deadline: Timer?
    private var simulatedMotion: Direction?
    private var lastSimMovement: TimeInterval = 0
    private var now: TimeInterval { ProcessInfo.processInfo.systemUptime }

    override init() {
        super.init()
        timer = Timer(timeInterval: 0.025, repeats: true) { [weak self] _ in self?.tick() }
        RunLoop.main.add(timer!, forMode: .common)
        record("SIM: use P to receive PONG. No physical hardware is being tested.")
    }

    func record(_ text: String) {
        log.append(ConsoleLine(text: text))
        if log.count > 200 { log.removeFirst(log.count - 200) }
    }

    deinit {
        timer?.invalidate()
        deadline?.invalidate()
    }

    func setSimulation(_ value: Bool) {
        guard value != simulation else { return }
        disconnect()
        simulation = value
        ready = value
        status = value ? "Simulation — no radio access" : "Disconnected — tap Scan"
        devices = []
    }

    func scan() {
        guard !simulation else { return }
        guard lifecycle.canStartConnection else {
            record("Cannot scan while a BLE connection is still cancelling.")
            return
        }
        guard let central else {
            self.central = CBCentralManager(delegate: self, queue: .main)
            return
        }
        guard central.state == .poweredOn else {
            record("Bluetooth unavailable: \(central.state.rawValue). Check permission and Settings.")
            return
        }
        devices = []
        central.scanForPeripherals(withServices: nil, options: [CBCentralManagerScanOptionAllowDuplicatesKey: false])
        scanning = true
        status = "Scanning all BLE advertisements"
        deadline?.invalidate()
        deadline = Timer.scheduledTimer(withTimeInterval: 10, repeats: false) { [weak self] _ in
            self?.stopScan()
        }
    }

    func stopScan() {
        central?.stopScan()
        scanning = false
        if lifecycle.canStartConnection && !simulation { status = "Disconnected — scan stopped" }
    }

    func connect(_ device: NearbyCar) {
        guard !simulation, let central else { return }
        guard lifecycle.beginConnect(device.id) else {
            record("Disconnecting previous BLE link; wait for its terminal callback before reconnecting.")
            return
        }
        stopScan()
        clearLink()
        peripheral = device.peripheral
        device.peripheral.delegate = self
        status = "Connecting to \(device.name)…"
        central.connect(device.peripheral)
        deadline?.invalidate()
        deadline = Timer.scheduledTimer(withTimeInterval: 15, repeats: false) { [weak self] _ in
            guard let self, !self.ready else { return }
            self.record("Connection/GATT timeout. Check power, range and characteristic selection.")
            self.disconnect()
        }
    }

    func disconnect() {
        deadline?.invalidate()
        stopScan()
        stop()
        let cancellationID = lifecycle.beginCancellation()
        clearLink()
        if let cancellationID, let peripheral, peripheral.identifier == cancellationID {
            central?.cancelPeripheralConnection(peripheral)
        } else if lifecycle.canStartConnection {
            peripheral = nil
        }
        ready = simulation
        status = simulation ? "Simulation — stopped" : "Disconnected"
    }

    private func clearLink() {
        inputEpoch += 1
        joystickInput.reset()
        turbo = false
        speed = Joystick.normalSpeed
        _ = session.cancel()
        active = nil
        ready = false
        endpoints = []
        endpointSelectionAvailable = false
        subscriptionInFlight = false
        txID = ""
        rxID = ""
        tx = nil
        rx = nil
        framer = LineFramer()
        distanceTelemetry.reset()
        distanceStatus = .waiting
        pendingServices = 0
        transport.clear()
    }

    private func completeTerminalLink(for peripheral: CBPeripheral) {
        if self.peripheral?.identifier == peripheral.identifier { self.peripheral = nil }
        clearLink()
        ready = simulation
        status = simulation ? "Simulation — no radio access" : "Disconnected"
    }

    func press(_ direction: Direction) {
        guard ready else { return }
        transmit(Wire.speed(speed))
        transmit(session.press(direction, now: now))
        active = session.active
    }

    func release(_ direction: Direction) {
        if let command = session.release(direction) { transmit(command) }
        active = session.active
    }

    func stop() {
        inputEpoch += 1
        joystickInput.reset()
        turbo = false
        speed = Joystick.normalSpeed
        transmit(session.cancel())
        active = nil
        simulatedMotion = nil
    }

    func moveJoystick(x horizontal: Double, y vertical: Double) {
        guard ready else { return }
        guard let direction = joystickInput.update(x: horizontal, y: vertical) else {
            if active != nil {
                transmit(session.cancel())
                active = nil
                simulatedMotion = nil
            }
            return
        }
        if active != direction { press(direction) }
    }

    func setTurbo(_ held: Bool) {
        turbo = held && ready
        speed = turbo ? Joystick.turboSpeed : Joystick.normalSpeed
        if ready, active != nil { transmit(Wire.speed(speed)) }
    }

    func setSpeed(_ value: Double) {
        speed = value
        if value == 0 { stop() }
        if ready { transmit(Wire.speed(value)) }
    }

    func ping() { if ready { transmit("P\n") } }

    private func tick() {
        if !simulation {
            let state = distanceTelemetry.state(now: now)
            if state != distanceStatus { distanceStatus = state }
        }
        if ready, let command = session.tick(now: now) { transmit(command) }
        if simulation, simulatedMotion != nil, now - lastSimMovement >= 0.5 {
            simulatedMotion = nil
            record("SIM RX: WATCHDOG STOP")
        }
    }

    var distanceLabel: String {
        if simulation { return "Simulation · no sensor" }
        switch distanceStatus {
        case .waiting: return "Waiting for sensor"
        case .unavailable: return "No echo / out of range"
        case .stale: return "Reading stale"
        case .centimeters(let value): return "\(value) cm"
        }
    }

    // Called only after the BLE delegate verifies peripheral and RX characteristic.
    func receiveTelemetry(_ bytes: [UInt8]) {
        guard ready, !simulation else { return }
        for line in framer.append(bytes) {
            if distanceTelemetry.receive(line, now: now) {
                distanceStatus = distanceTelemetry.state(now: now)
            }
            record("RX: \(line)")
        }
    }

    private func transmit(_ command: String) {
        if simulation {
            record("SIM TX: \(command.trimmingCharacters(in: .newlines))")
            if command == "P\n" { record("SIM RX: PONG") }
            if let direction = Direction(rawValue: String(command.prefix(1))), command.count == 2 {
                simulatedMotion = direction
                lastSimMovement = now
            }
            if command == "S\n" { simulatedMotion = nil }
            return
        }
        guard ready else { return }
        transport.enqueue(command)
        drainPendingWrites()
    }

    private func drainPendingWrites() {
        guard ready, let peripheral, let tx else { return }
        let type: CBCharacteristicWriteType = tx.properties.contains(.writeWithoutResponse) ? .withoutResponse : .withResponse
        let mode: BLEWriteMode = type == .withResponse ? .withResponse : .withoutResponse

        while let output = transport.next(
            mode: mode,
            canSendWithoutResponse: type == .withResponse || peripheral.canSendWriteWithoutResponse
        ) {
            let data = Data(output.utf8)
            guard data.count <= peripheral.maximumWriteValueLength(for: type) else {
                record("TX rejected: ATT write length too small")
                disconnect()
                return
            }
            peripheral.writeValue(data, for: tx, type: type)
            record("TX submitted: \(output.trimmingCharacters(in: .newlines)) (not an Arduino acknowledgement)")
            // With-response writes advance only from didWriteValueFor. Without-response
            // writes continue until Core Bluetooth reports backpressure.
            if type == .withResponse { return }
        }
    }

    func useSelectedEndpoints() {
        guard endpointSelectionAvailable, !subscriptionInFlight,
              let peripheral,
              lifecycle.isActive(peripheral.identifier),
              !ready,
              let write = endpoints.first(where: { $0.id == txID && $0.writable }),
              let receive = endpoints.first(where: { $0.id == rxID && $0.receivable }) else {
            record("Select a writable TX and notifying/indicating RX characteristic after discovery completes.")
            return
        }
        tx = write.characteristic
        rx = receive.characteristic
        endpointSelectionAvailable = false
        subscriptionInFlight = true
        peripheral.setNotifyValue(true, for: receive.characteristic)
        status = "Subscribing to RX…"
    }

    func centralManagerDidUpdateState(_ central: CBCentralManager) {
        if central.state == .poweredOn {
            if !simulation && lifecycle.canStartConnection { scan() }
        } else {
            record("Bluetooth state \(central.state.rawValue): poweredOff=4, unauthorized=3, unsupported=2.")
            disconnect()
        }
    }

    func centralManager(_ central: CBCentralManager, didDiscover peripheral: CBPeripheral,
                        advertisementData: [String: Any], rssi RSSI: NSNumber) {
        guard !simulation, scanning else { return }
        let name = advertisementData[CBAdvertisementDataLocalNameKey] as? String ?? peripheral.name ?? "Unnamed BLE device"
        let row = NearbyCar(peripheral: peripheral, name: name, rssi: RSSI.intValue)
        if let index = devices.firstIndex(where: { $0.id == row.id }) { devices[index] = row }
        else { devices.append(row) }
    }

    func centralManager(_ central: CBCentralManager, didConnect peripheral: CBPeripheral) {
        guard self.peripheral === peripheral,
              lifecycle.didConnect(peripheral.identifier),
              !simulation else {
            central.cancelPeripheralConnection(peripheral)
            return
        }
        status = "Discovering all services…"
        peripheral.discoverServices(nil)
    }

    func centralManager(_ central: CBCentralManager, didFailToConnect peripheral: CBPeripheral, error: Error?) {
        guard lifecycle.didFailToConnect(peripheral.identifier) else { return }
        record("Connect failed: \(error?.localizedDescription ?? "unknown reason")")
        completeTerminalLink(for: peripheral)
    }

    func centralManager(_ central: CBCentralManager, didDisconnectPeripheral peripheral: CBPeripheral, error: Error?) {
        guard lifecycle.didDisconnect(peripheral.identifier) else { return }
        record("Disconnected: \(error?.localizedDescription ?? "link closed"). Firmware watchdog must stop motors.")
        completeTerminalLink(for: peripheral)
    }

    func peripheral(_ peripheral: CBPeripheral, didDiscoverServices error: Error?) {
        guard self.peripheral === peripheral, lifecycle.isActive(peripheral.identifier) else { return }
        guard error == nil, let services = peripheral.services, !services.isEmpty else {
            record("Service discovery failed: \(error?.localizedDescription ?? "no services")")
            disconnect()
            return
        }
        endpoints = []
        endpointSelectionAvailable = false
        subscriptionInFlight = false
        pendingServices = services.count
        for service in services {
            record("GATT service \(service.uuid)")
            peripheral.discoverCharacteristics(nil, for: service)
        }
    }

    func peripheral(_ peripheral: CBPeripheral, didDiscoverCharacteristicsFor service: CBService, error: Error?) {
        guard self.peripheral === peripheral, lifecycle.isActive(peripheral.identifier), pendingServices > 0 else { return }
        if let error { record("Characteristic discovery: \(error.localizedDescription)") }
        for characteristic in service.characteristics ?? [] {
            let endpoint = Endpoint(characteristic: characteristic)
            endpoints.append(endpoint)
            record("GATT \(endpoint.label) write=\(endpoint.writable) notify=\(endpoint.receivable)")
        }
        pendingServices -= 1
        guard pendingServices == 0 else { return }
        endpointSelectionAvailable = true
        // Never guess an unrelated writable characteristic on another BLE device.
        if let uart = endpoints.first(where: {
            $0.characteristic.service?.uuid == CBUUID(string: "FFE0") &&
            $0.characteristic.uuid == CBUUID(string: "FFE1") && $0.writable && $0.receivable
        }) {
            txID = uart.id
            rxID = uart.id
            useSelectedEndpoints()
        } else {
            deadline?.invalidate()
            status = "Select TX/RX after checking the module documentation"
        }
    }

    func peripheral(_ peripheral: CBPeripheral, didUpdateNotificationStateFor characteristic: CBCharacteristic, error: Error?) {
        guard self.peripheral === peripheral,
              lifecycle.isActive(peripheral.identifier),
              characteristic === rx,
              subscriptionInFlight else { return }
        subscriptionInFlight = false
        guard error == nil, characteristic.isNotifying else {
            record("RX subscription failed: \(error?.localizedDescription ?? "notifications disabled")")
            disconnect()
            return
        }
        deadline?.invalidate()
        ready = true
        status = "Ready — verify P → PONG before motors"
        transmit("S\n")
        transmit(Wire.speed(speed))
    }

    func peripheral(_ peripheral: CBPeripheral, didUpdateValueFor characteristic: CBCharacteristic, error: Error?) {
        guard self.peripheral === peripheral, lifecycle.isActive(peripheral.identifier), characteristic === rx else { return }
        if let error { record("RX failed: \(error.localizedDescription)"); return }
        receiveTelemetry(Array(characteristic.value ?? Data()))
    }

    func peripheral(_ peripheral: CBPeripheral, didWriteValueFor characteristic: CBCharacteristic, error: Error?) {
        guard self.peripheral === peripheral, lifecycle.isActive(peripheral.identifier), characteristic === tx else { return }
        transport.didWriteWithResponse()
        if let error {
            record("Write failed: \(error.localizedDescription)")
            disconnect()
        } else {
            drainPendingWrites()
        }
    }

    func peripheralIsReady(toSendWriteWithoutResponse peripheral: CBPeripheral) {
        guard self.peripheral === peripheral, lifecycle.isActive(peripheral.identifier) else { return }
        drainPendingWrites()
    }
}
