# Arduino RC Car — MVP V1.0

This MVP supports an Arduino MEGA 2560 or a classic Arduino UNO, pairing an iPhone SwiftUI controller with an HM-10 BLE UART and an L298N motor driver. It is prepared for bench validation; Bluetooth, motor, and electrical operation have **not** been physically tested.

## Contents

- `ios/`: SwiftUI + Core Bluetooth application and XcodeGen specification.
- `ControlCore/`: pure Swift command scheduler, protocol, and receive framing tests.
- `firmware/ArduinoRCCar/`: one Arduino sketch with MEGA/UNO compile-time selection and shared parser/watchdog implementation.
- `firmware/tests/`: deterministic host C++ tests for parser, watchdog, board pins, UART selection, and sketch behavior.
- `docs/`: wiring, protocol, validation, and Bluetooth troubleshooting.

## Prerequisites

Xcode/Swift, [XcodeGen](https://github.com/yonaskolb/XcodeGen), and Arduino CLI with `arduino:avr` installed. The app targets iOS 17 and requires a physical iPhone for Core Bluetooth scanning; iOS Simulator cannot provide the HM-10 radio test.

## iPhone app

```sh
cd ios
xcodegen generate
open ArduinoRCCar.xcodeproj
```

The generated `.xcodeproj` is included; XcodeGen is only needed when regenerating it.

1. Connect and unlock your iPhone, trust the Mac, and select the **ArduinoRCCar** scheme and your physical iPhone in Xcode.
2. In Xcode Settings → Accounts, add your Apple Account. Under the app target → Signing & Capabilities, choose your Personal Team and automatic signing. Change the bundle identifier if Xcode reports it unavailable. Keep that change in `project.yml` if regenerating.
3. Enable Developer Mode on the iPhone if requested (Settings → Privacy & Security), following the restart/confirmation prompts.
4. Press Run. If iOS asks you to trust the developer, follow its Settings → General → VPN & Device Management instructions. A paid membership is not normally required for local Personal Team testing; free provisioning expires and may require rebuilding.
5. Hold the iPhone horizontally (either landscape orientation). The app starts in Simulation mode: drag the left joystick up/down/left/right to drive, return it to center or release to stop. Hold the right **TURBO** button for a boost; release it to return to normal. There is no speed slider or visible STOP button. Normal PWM is 50% (128/255), turbo is 100% (255/255); these are duty cycles, not safe supply-voltage limits. These are simulated commands, not proof of Bluetooth communication.
6. Open **Connection & tools** (this stops movement) for the Simulation toggle, BLE scanning, manual GATT selection, Ping, and debug console. Turn Simulation off and scan. Grant Bluetooth access when prompted, choose the HM-10, then send Ping and require a real `RX: PONG` before connecting motor power. Tap **Done** to return to driving. Backgrounding or leaving the driving view still stops movement.

The user confirmed the app is running on an iPhone in Simulation mode: held directions repeatedly emit `F`, release emits `S`, and Ping shows `PONG`. Timing was not measured. This is not Bluetooth or Arduino evidence; do not confuse a Core Bluetooth write acknowledgement with an Arduino response.

The app discovers all GATT services and characteristics. It automatically selects FFE0/FFE1 only when that characteristic is both writable and notifying/indicating; otherwise choose explicit writable TX and notify/indicate RX endpoints. See `docs/bluetooth-troubleshooting.md` before trying a physical link.

## Current Nano chassis: joystick + held turbo

Use [`firmware/NanoBluetoothCar/NanoBluetoothCar.ino`](firmware/NanoBluetoothCar/NanoBluetoothCar.ino) for the classic Nano + L9110S chassis. See its [wiring, protocol and checks](firmware/NanoBluetoothCar/README.md). Pins are unchanged from the working chassis: BLE RX/TX D2/D3, right motor A D10/D9, left motor B D6/D5. This firmware adds PWM speed, Ping and a 500 ms movement watchdog; the previously supplied minimal sketch ignored speed and had no watchdog. Install the new firmware before expecting Turbo or communication-loss stopping to work. Firmware and app are compiled locally, not installed or physically verified as part of this change. The local `feat/joystick-distance` branch adds display-only ultrasonic distance on D4 TRIG / D7 ECHO (not D0/D1), with no automatic braking. Its improved joystick uses relative touch acquisition and directional hysteresis. These changes are intentionally not uploaded or installed; `main` and tag `checkpoint-before-joystick-distance` preserve the private GitHub baseline.

The following section describes the earlier MEGA/UNO + L298N setup, not this Nano/L9110S chassis.

## Firmware

One sketch selects the board at compile time. It supports only these AVRs:

| Board | BLE UART | L298N direction pins | PWM enable pins |
| --- | --- | --- | --- |
| MEGA 2560 | Hardware `Serial1`: RX1 D19 from HM-10 TXD; TX1 D18 to HM-10 RXD through a divider | D22, D23, D24, D25 | D5, D6 |
| Classic UNO | `SoftwareSerial`: RX D10 from HM-10 TXD; TX D11 to HM-10 RXD through a divider | D2, D3, D4, D7 | D5, D6 |

Compile and upload the board you are actually using; do not use USB pins D0/D1 for the HM-10 on an UNO:

```sh
# MEGA 2560
arduino-cli compile --fqbn arduino:avr:mega firmware/ArduinoRCCar
arduino-cli upload -p /dev/your-serial-port --fqbn arduino:avr:mega firmware/ArduinoRCCar

# Classic UNO
arduino-cli compile --fqbn arduino:avr:uno firmware/ArduinoRCCar
arduino-cli upload -p /dev/your-serial-port --fqbn arduino:avr:uno firmware/ArduinoRCCar
```

Use the USB serial monitor at 9600 baud to test newline-terminated commands such as `P`, `V128`, `F`, and `S`; USB and HM-10 input have independent line framing. The motors always start stopped, and the firmware watchdog stops an active movement after 500 ms without another valid `F`, `B`, `L`, or `R` command. UNO `SoftwareSerial` interrupt behavior can add latency, so physical tests remain required.

## Built-in LED test — no motors required

The built-in **L LED (D13)** indicates an active direction command on UNO and MEGA.
No extra LED, resistor, app change or wiring is needed. It starts OFF, turns ON
for `F`, `B`, `L` or `R`, and turns OFF on `S` or movement-watchdog expiry.
It indicates command activity, not PWM speed or proof that motors are connected.
`P`, speed updates and malformed input do not extend the watchdog.

With motor power disconnected:

1. Reconnect the iPhone after uploading/resetting, with Simulation OFF.
2. Hold an arrow: the L LED should remain ON; release it or press STOP: OFF.
3. For an isolated watchdog check, use USB at 9600 baud with newline: send `F`
   **once**, without holding an app arrow. Expect the LED to turn OFF after about
   500 ms and `WATCHDOG STOP` on USB. Disconnect is also protected by this timeout,
   but the app may send STOP first, so an earlier turn-off alone does not prove
   watchdog expiry.

Opening USB serial or uploading may reset the board and interrupt BLE. The LED
may flash during the bootloader; application startup explicitly turns it OFF.
Timing must be checked on hardware; SoftwareSerial can introduce latency.

## Local checks

```sh
(cd ControlCore && swift test)
# Host checks compile the real sketch once for each supported board selection.
c++ -std=c++17 -Wall -Wextra -pedantic -Ifirmware/tests \
  -D__AVR_ATmega2560__ firmware/tests/control_protocol_test.cpp -o /tmp/rc-car-mega-tests && /tmp/rc-car-mega-tests
c++ -std=c++17 -Wall -Wextra -pedantic -Ifirmware/tests \
  -D__AVR_ATmega328P__ firmware/tests/control_protocol_test.cpp -o /tmp/rc-car-uno-tests && /tmp/rc-car-uno-tests
(cd ios && xcodegen generate)
```

Run the physical checklist in `docs/validation-checklist.md`; do not claim a successful BLE or motor test until it is observed. See `docs/verification.md` for the actual build/test results and remaining physical checks.

## External references

- [El Octavo Bit — Arduino Bluetooth car with an Android app](https://eloctavobit.com/proyectos-tutoriales-arduino/hacer-coche-controlado-por-bluetooth-arduino-aplicacion-android): saved for possible reference. Not yet reviewed; compatibility with this project's iOS/BLE setup has not been verified.
