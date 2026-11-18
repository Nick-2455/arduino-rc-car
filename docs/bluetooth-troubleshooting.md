# HM-10 Bluetooth troubleshooting

1. **No device appears:** confirm the HM-10 is powered at the voltage required by its exact adapter board, has common ground with the Arduino, is advertising, and is in iPhone BLE range. iPhone Settings does not list every BLE UART peripheral; use the app scanner.
2. **Connect fails or disconnects:** check the app debug console, module power stability, range, and that another central is not already connected. The app reports Core Bluetooth errors but cannot diagnose a damaged or misconfigured module remotely.
3. **Services/characteristics differ from FFE0/FFE1:** this is expected on some firmware or non-HM-10 devices. The app discovers all services and shows properties. Select only a writable TX and a notify/indicate RX characteristic documented for the module.
4. **Ping gets no PONG:** verify board-specific UART wiring. MEGA: TX D18 to HM-10 RXD and HM-10 TXD to RX D19. Classic UNO: TX D11 to HM-10 RXD and HM-10 TXD to RX D10; leave D0/D1 free for USB. The Arduino TX path needs the documented 5 V-to-3.3 V divider/level adapter unless the module proves tolerance. Confirm 9600 baud and LF termination. Test `P` over USB first. UNO SoftwareSerial cannot reliably receive while transmitting; test Ping while stopped and avoid overlapping commands.
5. **Commands are garbled:** do not share one parser across USB and BLE. This firmware already separates them; remaining causes are incorrect baud, crossed wires, missing ground, or electrical noise.
6. **Motors do not stop:** remove motor power immediately, then test `S` and the 500 ms watchdog with wheels raised. A lost BLE connection is protected by watchdog timeout, not an immediate radio notification to Arduino.

Never diagnose by bypassing the RX level conversion or tying regulator outputs together. See `wiring.md`.
