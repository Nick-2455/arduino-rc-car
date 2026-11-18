# Verification record

Date: 2026-11-04. Results cover source, automated host behavior, compilation and user-confirmed iPhone simulation; physical Arduino/BLE/motor operation remains unverified.

## Environment observed

- Xcode 27.1 (27A9275), Swift 6.4; iOS and iOS Simulator SDK 27.1.
- Arduino CLI 1.5.1 and Arduino AVR core 1.8.6 already installed.
- XcodeGen already installed. No tools or dependencies installed for this task.
- Arduino CLI board discovery showed no connected MEGA/UNO.

## Passed

| Check | Actual result |
| --- | --- |
| `swift test` in `ControlCore` | 10 tests, zero failures. |
| Initial host C++ test in README | Exit 0; included the real MEGA sketch through a host Arduino stub. The current cross-board follow-up results are recorded below. |
| `arduino-cli compile --fqbn arduino:avr:mega firmware/ArduinoRCCar` | Exit 0. |
| Xcode Debug, generic iOS Simulator, signing disabled | BUILD SUCCEEDED. |
| Xcode Debug, generic iOS device, signing disabled | BUILD SUCCEEDED. |
| Generated Xcode project `plutil -lint` | OK. |

Xcode commands, from `ios/`:

```sh
xcodegen generate
xcodebuild -project ArduinoRCCar.xcodeproj -scheme ArduinoRCCar \
  -configuration Debug -destination 'generic/platform=iOS Simulator' \
  -derivedDataPath .build/simulator CODE_SIGNING_ALLOWED=NO build
xcodebuild -project ArduinoRCCar.xcodeproj -scheme ArduinoRCCar \
  -configuration Debug -destination 'generic/platform=iOS' \
  -derivedDataPath .build/device CODE_SIGNING_ALLOWED=NO build
```

Swift tests cover wire commands/PWM conversion, 100 ms scheduling and release,
old-release/new-press ordering, bounded fragmented receive framing, diagnostic
writes under backpressure, STOP queue priority, acknowledgement draining,
cancellation/reconnect lifecycle and wrong-peripheral callbacks. Firmware host
checks cover parser rejection, watchdog boundary/rollover, real-sketch startup,
PWM, LF PONG, and V/P/invalid-input not refreshing the movement watchdog.

## UNO + MEGA follow-up

The single sketch was updated with compile-time support for a MEGA 2560
(`Serial1`, D22/D23/D24/D25) and a classic UNO (`SoftwareSerial`, RX D10 and
TX D11; D2/D3/D4/D7). No upload, serial-monitor, BLE, or motor interaction was
performed for this follow-up.

| Check | Actual result |
| --- | --- |
| RED: UNO host check against the prior MEGA-only sketch | Exit 1: the new UNO expectation could not find `bleSerial` or its RX/TX mapping. |
| GREEN: UNO host sketch test | Exit 0 with `-D__AVR_ATmega328P__`. It checks the SoftwareSerial D10/D11 mapping and 9600 baud, boot STOP, USB/BLE PONG, GPIO directions, PWM, immediate STOP, independent framing, and the 499/500 ms watchdog boundary. |
| MEGA regression host sketch test | Exit 0 with `-D__AVR_ATmega2560__`, covering the same observable behavior and retained D22/D23/D24/D25 pins. |
| MEGA baseline-vs-change public-sketch probe | Exit 0: a temporary copy of the pre-change sketch and the changed sketch produced identical startup, USB/BLE PONG, direction, PWM, STOP, watchdog, UART-log, and GPIO output. |

The iPhone app was user-confirmed as installed and running in Simulation mode:
held direction repeatedly emitted `F`, release emitted `S`, and Ping showed
`PONG`. Repeat timing was not measured. This remains simulation-only evidence,
not a physical Arduino or BLE result. Final Arduino CLI builds of the new source
both exited 0: UNO 4708 bytes flash / 377 bytes RAM; MEGA 4648 bytes flash /
417 bytes RAM. Both per-board host tests also exited 0 in the parent's final check.
An independent verifier found no deterministic firmware blocker and confirmed
mapping, protocol, watchdog and unsupported-target rejection. SoftwareSerial
interrupt masking/half-duplex operation and serial logging can delay processing;
the 500 ms watchdog is not a certified wall-clock safety guarantee.

Independent verification reproduced a dropped physical Ping, a CRLF/LF response
mismatch and missing ENA/ENB jumper guidance. These were corrected, alongside
serialized connection cancellation and discovery/subscription gating. Regression
tests passed after corrections. Initial failing tests and outcomes are recorded
in `../../odd/tasks/arduino-rc-car.md`; no physical success is inferred from them.

## Warnings and verification limits

- Xcode warns that AppIntents metadata extraction is skipped because this app does
  not depend on AppIntents. No AppIntents features are requested.
- Standalone SourceKit/LSP reports `No such module 'ControlCore'` in the iOS files:
  its index does not resolve the local Xcode package context. Both real Xcode
  target builds resolve and compile that package successfully. LSP is not clean.
- Native read-only assessment could not inspect the unborn parent Study repository
  because of unrelated untracked content. Risk escalation retained the independent
  verifier requirement; that verifier ran. RDD remains **disabled/unmanaged**.
- No commits or publishing: the enclosing Study repository has no baseline and
  contains unrelated coursework outside this project.

## Not performed — hardware/user steps

- Live SwiftUI cancellation, backgrounding and multi-touch validation beyond the
  user-confirmed simulation hold/release and Ping checks.
- Actual USB upload/Serial Monitor test on either UNO or MEGA.
- BLE discovery, physical Ping/PONG, HM-10 electrical/UART validation.
- Motor direction, PWM, electrical supply and physical watchdog-stop validation.

Next: follow `validation-checklist.md` using the UNO at home: upload via USB,
then USB Ping first; HM-10 Ping with motor power disconnected;
finally movement and link-loss tests with wheels raised. Confirm board-specific
power/logic levels and remove ENA/ENB jumpers before connecting PWM pins.
