# MEGA 2560 and classic UNO wiring

Select the wiring for the board you compile. Turn off and disconnect USB, the Arduino logic supply, and the motor supply before inserting or moving any wire or jumper.

## L298N motor driver

| Signal | MEGA 2560 | Classic UNO |
| --- | --- | --- |
| IN1 | D22 | D2 |
| IN2 | D23 | D3 |
| IN3 | D24 | D4 |
| IN4 | D25 | D7 |
| ENA (PWM) | D5 | D5 |
| ENB (PWM) | D6 | D6 |
| Ground | GND | GND |

Connect L298N OUT1/OUT2 to the left motor and OUT3/OUT4 to the right motor. If a motor direction is reversed, reverse that motor's pair in its connector only while power is removed.

Before connecting D5 to ENA and D6 to ENB, **remove the ENA and ENB enable jumpers**. Those jumpers otherwise hold the channels enabled and bypass PWM speed control. They are separate from the L298N board's `5V-EN` regulator jumper; do not remove or fit `5V-EN` based on the ENA/ENB instruction.

## HM-10 UART

USB `Serial` remains at 9600 baud for commands and debug output on both boards. Do **not** connect the HM-10 to UNO D0/D1, because those pins are USB serial.

```text
Arduino MEGA                    HM-10 UART adapter
------------                    --------------------
D18 / TX1 --- 1 kΩ ---+-------> RXD
                       |
                      2 kΩ
                       |
GND ------------------+         (about 3.33 V at RXD)
D19 / RX1 <-------------------- TXD
GND --------------------------> GND
```

```text
Classic Arduino UNO             HM-10 UART adapter
-------------------             --------------------
D11 / SoftwareSerial TX - 1 kΩ ->+-------> RXD
                                  |
                                 2 kΩ
                                  |
GND -----------------------------+        (about 3.33 V at RXD)
D10 / SoftwareSerial RX <---------------- TXD
GND ----------------------------> GND
```

- The sketch configures the MEGA's hardware `Serial1` at 9600 baud (TX1 D18, RX1 D19).
- The UNO uses the Arduino-core `SoftwareSerial` library at 9600 baud: D10 is RX from HM-10 TXD and D11 is TX to HM-10 RXD. `SoftwareSerial` interrupt handling can add latency; verify its behavior on the physical car.
- HM-10 UART logic is commonly 3.3 V. Unless the exact adapter documentation proves its RX input is 5 V tolerant, use a level shifter or the shown 1 kΩ/2 kΩ divider between the board's **TX** pin (MEGA D18 or UNO D11) and HM-10 RXD. It produces about 3.33 V from 5 V.
- A 3.3 V HM-10 TXD is commonly usable by a 5 V Arduino RX input, but that is not a guarantee: confirm the MCU input-high requirement for the actual supply voltage and conditions, and the adapter's output specification.
- Identify the actual adapter's printed power and UART markings—normally `VCC`, `GND`, `TXD`, and `RXD`—before wiring. `VCC` requirements are **board-dependent**: some four-pin breakouts explicitly mark a regulated `5V` input, while bare modules or boards marked `3.3V` must receive only 3.3 V. Supply only the voltage printed on and specified for the exact board; never infer it solely from a four-pin layout.
- All logic and motor-control grounds need a common reference. This does not mean joining independent positive regulator outputs.
- Power motors from a suitably rated, independent motor supply. Motor startup/stall current and noise can reset either Arduino if they share an undersized source. Do not assume four AA batteries can power the Arduino, HM-10, L298N, and two motors reliably.
- Check the L298N board's 5 V regulator/jumper documentation before wiring it. Do **not** connect the L298N regulator output and the Arduino 5 V rail together unless the exact power design explicitly requires and supports it.
- Test with wheels raised and a current-limited supply first.
