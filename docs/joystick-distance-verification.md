# Joystick and distance: local verification

## Scope and checkpoint

Private baseline: https://github.com/Nick-2455/arduino-rc-car, commit `c89ba0b`, tag `checkpoint-before-joystick-distance`.
Local branch: `feat/joystick-distance`. Implementation commits remain unpushed. Initially no deployment was allowed; the later explicit request “a ver carga la app, ya conecte el iphone” authorized app-only installation. Signed iPhone build and devicectl app installation passed (job-21, exit 0). No debugger launch or Nano firmware upload occurred.
User selections: improve joystick + turbo; display distance only. Automatic braking is explicitly excluded.

## Observed results

- Baseline diagonal-jitter reproduction: RED (right changed to forward with a 0.01 perturbation).
- Joystick unit tests and simulation/model integration: GREEN after correcting a test that incorrectly treated near-diagonal jitter as an intentional turn.
- Sensor host test before implementation: RED (expected D frames absent).
- Swift telemetry tests before implementation: RED (new type absent).
- Current Swift suite, model simulation integration, Nano AVR compilation and iOS simulator build: PASS.
- Actual-sketch host tests: exact D2/D100/D400/D-1 frames, 250 ms sampling cadence, bounded 25 ms echo timeout, missing/out-of-range echo, watchdog expiry across timeout and millis rollover: PASS.
- 10 cm is display-only; motor output unchanged: PASS.
- Existing Nano controls, alternate NanoL9110 sketch, original MEGA and UNO parser/watchdog sketches: PASS.
- Scratch differential against commit 192876e: F/B/L/R/S/V0/V128/V255/P with D123 input produced identical stdout, stderr, exit status and motor GPIO outputs. No test depends on Git history.
- `git diff --check main...HEAD`: PASS.
- Active LSP check: one file clean, three timed out. Three standalone missing-module/include findings were marked false-positive based on successful full compiler checks. This is not a claim of complete LSP coverage.

## Spec verdicts

- S1: PASS. Remote confirmed private; baseline and tag uploaded before source edits; only ArduinoRCCar sources/docs included, not build caches or course documents.
- S2: PASS in deterministic local checks. Relative touch acquisition and neutral/axis hysteresis added, normal/turbo 50/100 retained, cancellation and stale-touch invalidation retained. Physical gesture quality remains unverified.
- S3: PASS in deterministic local checks. New firmware uses TRIG D4/ECHO D7, publishes distance without braking, and the app shows measured/unavailable/stale/waiting states. Simulation does not manufacture sensor evidence. Actual sensor remains physically unchanged; real readings remain unverified.
- S4: PASS under updated authorization. No deployment was performed until the later app-only request. The iPhone app is now installed; firmware upload, sensor rewiring and physical launch/testing remain unperformed.

## Remaining proof and rollback boundary

Independent technical verification is unavailable under the user's explicit instruction “hazlo tu, no workers”. Risk: item 3 (existing shared input/model/serial-loop behavior). No independent approval is claimed. Receipt-driven review remains disabled/unmanaged.
Physical checks and real-phone visual/gesture checks are not run because deployment was explicitly prohibited. The next deployment needs a new authorization, sensor wiring D4/D7 with all power disconnected, and isolated bench checks with wheels raised. This is not a safety approval for driving or automatic braking.
Rollback boundary: local commits `192876e` and `2cbb0c0` contain the joystick and distance behavior respectively; baseline main/tag remains unchanged. Reverting must preserve any subsequent human edits; no rollback was performed.
Engram task mirror was unavailable (runtime contract HTTP 404); local task document remains authoritative.
