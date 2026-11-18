# Validation checklist

## Select the board before any upload

- [ ] Choose exactly one target: **MEGA 2560** or **classic UNO**.
- [ ] Match the L298N and HM-10 wiring to that target in `wiring.md`.
- [ ] For MEGA, use Serial1 D18 TX1 / D19 RX1 and compile `--fqbn arduino:avr:mega`.
- [ ] For UNO, use SoftwareSerial D11 TX / D10 RX, keep D0/D1 for USB serial, and compile `--fqbn arduino:avr:uno`.
- [ ] Put a divider or level shifter between the selected board TX pin and HM-10 RXD.

## Offline checks

- [ ] Run `swift test` from `ControlCore`.
- [ ] Run the host C++ sketch test twice: once with `-D__AVR_ATmega2560__` and once with `-D__AVR_ATmega328P__`.
- [ ] Compile the selected sketch with its matching Arduino CLI FQBN. Compile both targets when validating cross-board support:
  - `arduino-cli compile --fqbn arduino:avr:mega firmware/ArduinoRCCar`
  - `arduino-cli compile --fqbn arduino:avr:uno firmware/ArduinoRCCar`
- [ ] Generate the Xcode project with `cd ios && xcodegen generate`.

## USB firmware check (no HM-10 required)

- [ ] Upload to the selected MEGA 2560 or classic UNO and open USB Serial Monitor at 9600 baud with newline enabled.
- [ ] Confirm the board-specific boot message says motors are stopped.
- [ ] Send `P`; observe `PONG` with LF framing.
- [ ] With wheels raised, send `V80`, then `F`; verify motion and `S` immediate stop.
- [ ] Send `F` once; observe `WATCHDOG STOP` within roughly 500 ms.
- [ ] Send malformed `V256`, `Fx`, a non-ASCII line, and an overlong line; verify no speed/direction change.

## BLE and iPhone check (hardware required)

- [ ] Verify power, common ground, the selected board TX level shifting, and HM-10 baud before applying motor power.
- [ ] In the app, disable Simulation, scan, select HM-10, and inspect discovered services/characteristics.
- [ ] Confirm the selected TX is writable and RX can notify/indicate. Do not assume FFE0/FFE1 if discovery differs.
- [ ] Send Ping and observe `PONG` in the debug console.
- [ ] Hold each direction: observe command repeats about every 100 ms; release: observe `S`.
- [ ] Move the phone out of range or disconnect; verify the firmware watchdog stops motors.
- [ ] Test only with wheels raised first, then at low speed in a clear area.

## Recorded non-hardware observation

- [x] The user reported the installed iPhone app running in Simulation mode: held directions repeatedly emitted `F`, release emitted `S`, and Ping showed `PONG`. Repeat timing was not measured. This does not validate Bluetooth, an HM-10, Arduino firmware, wiring, motors, or the watchdog.

No other checkbox above is completed by this repository alone; record physical observations separately.
