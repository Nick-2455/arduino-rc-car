# Classic Nano + L9110S controller

Separate sketch for the classic 5 V ATmega328P Nano. Not for Nano Every, Nano 33 or Nano ESP32. Does not modify the MEGA/L298N sketch. The iOS application's command protocol is unchanged. Ultrasonic sensing is not implemented.

## Rewire with all power disconnected

Use printed signal labels, not wire colors or physical header position. On the expansion board, digital commands go to **S (signal)**, not the adjacent V or G row. Remove previous accessory wiring from the pins below before reusing them.

| Nano | Destination |
| --- | --- |
| D3 PWM | L9110 A-1A / A-IA |
| D5 PWM | L9110 A-1B / A-IB |
| D6 PWM | L9110 B-1A / B-IA |
| D9 PWM | L9110 B-1B / B-IB |
| D10 RX | Bluetooth TXD |
| D11 TX | Bluetooth RXD **through divider** |
| GND | Driver GND and Bluetooth GND; common with motor supply negative |

Motor A (left) connects to the pair labeled MOTOR A. Motor B (right) connects to MOTOR B. With one motor, connect only MOTOR A; turning commands do not steer a one-motor car. Disconnect all power before swapping a motor's two wires to correct physical direction.

Bluetooth divider, using three 1 kΩ resistors:

```text
Nano D11 -- 1k --+-- Bluetooth RXD
                |
                1k
                |
                1k
                |
               GND
```

Leave Bluetooth STATE/EN unused in normal communication mode. Keep the previously verified Bluetooth module VCC supply; the code does not establish whether the module accepts 5 V. Do not connect Bluetooth to the raw battery pack. D0/D1 remain dedicated to USB serial.

## Power is NOT yet approved

Do not energize the motor circuit until the actual driver, motor ratings, startup/stall current and expansion-board power routing are checked. The module is visually consistent with L9110S, but chip markings have not been confirmed. Do not use the old L298N diagram for this module: there are no separate ENA/ENB inputs.

Two 3.7 V lithium-ion cells in series reach 8.4 V fully charged. Driver voltage tolerance does not establish motor compatibility. PWM percentage is not a protective voltage regulator. Do not power motors from Nano 5 V or USB, or connect USB and the battery-powered expansion board together until their power-routing/backfeed behavior is verified. Neither USB nor the expansion board is confirmed to charge the cells; use an appropriate charger.

Use approximately 10 kΩ pull-downs from each of the four driver control inputs to GND if the module does not already provide them. Firmware cannot guarantee defined GPIO during bootloader/reset, or protection during MCU failure. Keep motor power off during uploads and wiring. Secure the chassis with wheels clear of the table for bench checks.

## Commands and behavior

USB and BLE UART: 9600 baud, newline-terminated ASCII. Separate framing on each input.

| Command | Effect |
| --- | --- |
| `F`, `B` | Forward / backward |
| `L`, `R` | Opposite motor directions to turn |
| `S` | Both driver input pairs low; built-in LED off (not an instantaneous mechanical brake guarantee) |
| `V0`–`V255` | PWM duty; initial value 89. V0 stops; raising speed alone does not restart movement |
| `P` | Exact `PONG\n` reply on the requesting port |

Only valid F/B/L/R commands renew a 500 ms movement watchdog. The app repeats movement while held and sends S on release. Ping, speed and invalid input do not renew movement. LED L indicates commanded nonzero movement, not measured motor motion. Invalid/overlong input is ignored through newline. SoftwareSerial can affect timing; hardware testing remains necessary.

## Build and upload

From this directory:

```sh
arduino-cli compile --fqbn arduino:avr:nano:cpu=atmega328 .
# Only after identifying the actual connected Nano and with motor power OFF:
arduino-cli upload -p /dev/ACTUAL_NANO_PORT --fqbn arduino:avr:nano:cpu=atmega328 .
```

Some classic Nano clones need `cpu=atmega328old` instead. Both use the same pin mapping; select based on the actual bootloader, not as an automatic upload retry. No board has been uploaded as part of creating this sketch.

Host regression check from the ArduinoRCCar directory:

```sh
c++ -std=c++17 -Wall -Wextra -pedantic -Ifirmware/tests firmware/tests/nano_l9110_test.cpp -o .build/nano-l9110-tests
.build/nano-l9110-tests
```

The local ControlProtocol.h is an unchanged copy of the existing parser/watchdog, kept here so this sketch can be opened and compiled independently in Arduino IDE. It does not share edits with the MEGA version.

## Verification limits

Host tests exercise the actual sketch via serial streams and GPIO stubs: pin assignments, startup stop, F/B/L/R/S/P/V, framing, rejected input, watchdog boundaries, hold refresh and timer rollover. This does not validate electrical safety, motor current, radio operation, reset behavior or wheels on hardware. No independent worker verification is performed because the user explicitly requested no workers.
