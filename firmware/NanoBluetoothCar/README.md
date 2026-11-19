# Nano chassis: joystick and held turbo

Classic 5 V ATmega328P Nano + L9110S-compatible dual motor driver. This is the current chassis firmware, not the earlier MEGA/L298N sketch or the alternative NanoL9110 pinout. The actual chip marking, supply path and motor current ratings still need physical confirmation. A standard HC-SR04-style frontal ultrasonic sensor reports distance only; it does not brake or alter motor commands.

## Existing wiring: unchanged

| Nano signal | Connection |
| --- | --- |
| D2 | Bluetooth TXD (Nano SoftwareSerial RX) |
| D3 | Bluetooth RXD via the existing 1 kΩ / 2 kΩ divider (Nano TX) |
| D10 | Motor A input 1A; right motor |
| D9 | Motor A input 1B; right motor |
| D6 | Motor B input 1A; left motor |
| D5 | Motor B input 2A; left motor |
| D4 | Ultrasonic TRIG (move from D0 before a future deployment) |
| D7 | Ultrasonic ECHO (move from D1 before a future deployment) |
| GND | Common ground for Nano, driver, sensor and Bluetooth |

On the expansion board use the **S** pin for digital signals, not V or G. Bluetooth divider: D3 → 1 kΩ → RXD junction → 1 kΩ → 1 kΩ → GND. Keep the already verified Bluetooth VCC supply; do not connect it to the raw cell pack. Driver VCC supply must be checked independently; V0/V7 are supply-rail labels, not voltage specifications. Do not power motors from USB/Nano 5 V. Keep motor power OFF during upload and wiring; do not combine USB and external power without checking expansion-board power routing/backfeed behavior. Two series Li-ion cells can reach 8.4 V: neither driver tolerance nor PWM percentages guarantee motor compatibility.

## App controls

- Left joystick chooses one of four directions, not proportional steering. Each touch starts from its own contact point; touching off-center does not immediately move the car. Drag relative to that point. A 20% entry dead zone, 14% return dead zone and 15% axis-change margin suppress neutral/diagonal jitter. Deliberate turns and reversals remain available. Release, cancellation, center, opening Connection & tools, backgrounding and link teardown cancel movement.
- Normal duty is 50% (`V128`); hold the right TURBO button for 100% (`V255`). Turbo alone does not start movement; release restores normal duty. A full joystick release/cancellation clears Turbo; lift and press Turbo again for another boost.
- No visible STOP button or speed slider. The stop command remains part of the protocol and is sent automatically.
- A held joystick is invalidated when the model stops or a connection is torn down. Reconnection or foregrounding must not resume a stale touch; lift and touch again.
- Existing Simulation, BLE scanning, endpoint selection, Ping and logs remain in Connection & tools.

Both app and new firmware are required. The prior minimal sketch understands directions and STOP but ignores speed and lacks watchdog protection.

## Front distance display (no automatic braking)

For a confirmed 5 V HC-SR04-style sensor on this classic 5 V Nano: TRIG → D4, ECHO → D7, VCC → verified regulated 5 V, GND → common GND. Follow the sensor's printed pin labels. Do not use raw batteries or D0/D1; those pins belong to USB serial. Rewire only with all power disconnected and only when deployment is authorized. Motor and Bluetooth pins are unchanged.

Firmware samples every 250 ms and sends `D<cm>\n` on USB and BLE. Valid integer range is 2–400 cm; timeout/out-of-range is `D-1\n`, never measured zero. Echo waiting is explicitly limited to 25 ms; this can add control latency, so physical timing still needs verification. The motor watchdog is checked again after sampling, including when the wait crosses its deadline.

The app displays centimeters, “Waiting for sensor”, “No echo / out of range”, or “Reading stale” after one second without a valid telemetry frame. Simulation explicitly says “Simulation · no sensor” and never invents a real distance. Malformed data does not refresh an old reading. Disconnect clears readings. **Distance is informational only: even a 10 cm reading does not stop movement in this iteration.**

## UART protocol and firmware behavior

9600 baud, newline-terminated ASCII (`\n`, optional preceding `\r`). USB and BLE frame independently. Input is bounded and malformed/oversized frames are ignored through newline.

| Command | Result |
| --- | --- |
| `F`, `B`, `L`, `R` | Forward, backward, left, right; renew 500 ms watchdog |
| `S` | Both input pairs low, movement cleared, LED off |
| `V0`–`V255` | PWM duty; zero cancels movement, increasing duty alone cannot restart |
| `P` | Exact `PONG\n` response on the requesting serial port |

Motor A is right and B left, matching the supplied working sketch. Direction reversal first clears all four inputs. Default PWM is 128; only valid movement renews the watchdog. App holds repeat movement every 100 ms. Ping, speed and invalid input do not extend movement. LED L indicates nonzero commanded motion, not measured motor movement. Serial timing, bootloader/reset and actual stopping distance require hardware tests. Software watchdog cannot protect against every MCU/driver failure or instantaneous mechanical motion. If the module lacks input pull-downs, add approximately 10 kΩ from each control input to GND to keep inputs defined during reset, after checking the board with the instructor.

## Build and host tests

From `ArduinoRCCar/`:

```sh
(cd ControlCore && swift test)
c++ -std=c++17 -Wall -Wextra -pedantic -Ifirmware/tests firmware/tests/nano_bluetooth_joystick_test.cpp -o .build/nano-joystick-tests
.build/nano-joystick-tests
arduino-cli compile --fqbn arduino:avr:nano:cpu=atmega328 firmware/NanoBluetoothCar
xcodebuild -project ios/ArduinoRCCar.xcodeproj -scheme ArduinoRCCar -sdk iphonesimulator -destination 'generic/platform=iOS Simulator' -derivedDataPath .build/landscape-ios CODE_SIGNING_ALLOWED=NO build
```

Simulation/model integration test (macOS with SwiftUI and CoreBluetooth; no radio is accessed):

```sh
CHECK="$PWD/.build/joystick-model-check"
mkdir -p "$CHECK"
swiftc -emit-library -emit-module -module-name ControlCore ControlCore/Sources/ControlCore/ControlCore.swift -emit-module-path "$CHECK/ControlCore.swiftmodule" -o "$CHECK/libControlCore.dylib"
swiftc -I "$CHECK" -L "$CHECK" -lControlCore -Xlinker -rpath -Xlinker "$CHECK" ios/Sources/CarModel.swift ios/tests/main.swift -o "$CHECK/check"
"$CHECK/check"
```

Additional host sensor check from `ArduinoRCCar/`:

```sh
c++ -std=c++17 -Wall -Wextra -pedantic -Ifirmware/tests firmware/tests/nano_distance_test.cpp -o .build/nano-distance-tests
.build/nano-distance-tests
```

The local `ControlProtocol.h` is an unchanged copy of the earlier parser/watchdog, enabling this sketch to compile independently. No shared parser was modified.

## Evidence and remaining checks

Observed: Swift unit tests, actual sketch host tests, simulation/model integration test, Nano AVR compilation and iOS simulator build passed. LSP had standalone missing-module/include-context findings (compiler checks passed); two active LSP probes timed out, so they are not clean evidence. Firmware and app have not been uploaded/installed as part of this joystick change. Independent verification is not available under the user's no-workers instruction.

Before driving: inspect supply/current compatibility, mount wheels clear of the table, install both versions with motor power OFF, verify normal/turbo/release, rotate/background/open settings during a hold and ensure no resumed motion. Test the 500 ms watchdog in isolated USB bench conditions (send one F, stop sending commands; do not hold the app joystick). Only then test actual BLE interruption. Keep a physical power switch accessible. Confirm visual fit on the real phone and both landscape orientations. This document does not claim electrical or physical validation.
