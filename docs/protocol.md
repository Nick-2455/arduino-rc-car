# UART/BLE protocol

Every command is printable ASCII and ends with LF (`\n`). CRLF is accepted for serial-monitor convenience. Each source (USB `Serial` and the board-selected BLE UART) has independent framing, so bytes from one source cannot complete a line from the other. The MEGA uses `Serial1`; the classic UNO uses `SoftwareSerial` on RX D10 and TX D11. Both run at 9600 baud.

| Command | Effect |
| --- | --- |
| `F\n` | Drive forward and reset the 500 ms movement watchdog. |
| `B\n` | Drive backward and reset the watchdog. |
| `L\n` | Pivot left and reset the watchdog. |
| `R\n` | Pivot right and reset the watchdog. |
| `S\n` | Emergency stop immediately. |
| `Vxxx\n` | Set PWM speed, decimal `0` through `255`; does not reset watchdog. |
| `P\n` | Respond `PONG\n` on the same input source; does not reset watchdog. |

Examples: `F\n`, `V128\n`, `P\n` → `PONG\n`.

The parser rejects malformed, non-ASCII, empty, and overlong lines. Rejected input makes no change to direction, speed, or watchdog state. The firmware starts stopped. When motors are active, only another valid movement command can extend the watchdog; after 500 ms it stops the motors. Unsigned 32-bit subtraction makes that timeout safe across `millis()` rollover.

The iPhone sends the held direction immediately and repeats it every 100 ms, then sends `S\n` upon release, cancellation, scene deactivation, simulation-mode change, or link teardown. `S` has priority over queued non-safety BLE writes.
