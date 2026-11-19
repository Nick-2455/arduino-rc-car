// Host-side simulation integration check. Compile with CarModel.swift and ControlCore.
import Foundation

func check(_ condition: @autoclosure () -> Bool, _ message: String) {
    precondition(condition(), message)
}
let model = CarModel()
check(model.simulation && model.ready, "Start in simulation without accessing the radio")
let initialLog = model.log.count
model.receiveTelemetry(Array("D50\n".utf8))
check(model.distanceStatus == .waiting && model.distanceLabel == "Simulation · no sensor", "Simulation cannot display a fake hardware reading")
check(model.log.count == initialLog, "Simulation does not accept radio telemetry")
model.moveJoystick(x: 0, y: 0)
check(model.log.count == initialLog, "Neutral cannot start movement")
model.moveJoystick(x: 0, y: -1)
check(model.active == .forward, "Joystick forward")
check(model.log.suffix(2).map(\.text) == ["SIM TX: V128", "SIM TX: F"], "Speed before direction")
let heldLog = model.log.count
model.moveJoystick(x: 0, y: -0.8)
check(model.log.count == heldLog, "Drag updates do not flood movement writes")
model.setTurbo(true)
check(model.turbo && model.log.last?.text == "SIM TX: V255", "Held turbo raises PWM")
model.setTurbo(false)
check(!model.turbo && model.log.last?.text == "SIM TX: V128", "Turbo release restores normal speed")
model.moveJoystick(x: 0.8, y: -0.4)
check(model.active == .right, "Intentional turn changes direction")
let diagonalLog = model.log.count
model.moveJoystick(x: 0.59, y: -0.6)
check(model.active == .right && model.log.count == diagonalLog, "Diagonal jitter neither turns nor floods BLE")
model.moveJoystick(x: -1, y: 0)
check(model.active == .left && model.log.last?.text == "SIM TX: L", "Direction change")
model.moveJoystick(x: 0, y: 0)
check(model.active == nil && model.log.last?.text == "SIM TX: S", "Center stops")
model.setTurbo(true)
check(model.active == nil, "Turbo alone cannot move the car")
model.moveJoystick(x: 0, y: -1)
check(model.log.suffix(2).map(\.text) == ["SIM TX: V255", "SIM TX: F"], "Turbo may be held before joystick")
let epoch = model.inputEpoch
model.stop()
check(model.active == nil && !model.turbo && model.inputEpoch > epoch, "Release/cancel invalidates held input")
check(model.log.last?.text == "SIM TX: S", "Release transmits STOP")
model.setSimulation(false)
let disconnectedLog = model.log.count
model.receiveTelemetry(Array("D50\n".utf8))
check(model.distanceStatus == .waiting && model.distanceLabel == "Waiting for sensor", "Disconnected telemetry is ignored")
model.moveJoystick(x: 1, y: 0)
model.setTurbo(true)
check(model.active == nil && !model.turbo && model.log.count == disconnectedLog, "No driving while disconnected")
model.setSimulation(true)
check(model.active == nil && !model.turbo, "Mode change cannot resume movement")
model.ping()
check(model.log.last?.text == "SIM RX: PONG", "Existing simulated Ping still works")
print("PASS: joystick/model simulation, normal/turbo ordering, center/release, cancellation epoch, disconnected guards and Ping")
