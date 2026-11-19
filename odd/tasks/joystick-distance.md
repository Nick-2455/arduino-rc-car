# Joystick stability and distance display
Checkpoint: c89ba0b / checkpoint-before-joystick-distance, backed up to private Nick-2455/arduino-rc-car.
Work remains on a local feature branch; no firmware upload or app installation.

## Specs
S1. "haz un checkpoint antes de hacer algo, o mas facil un repo en github" → selected "GitHub privado (recomendado)". Preserve baseline before implementation, publish only the ArduinoRCCar checkpoint privately.
S2. "el jostick esta raro, yo creo que hay que mejorarlo para que agarre mejor las senales" → selected "Mejorar joystick + turbo". Improve gesture acquisition/directional stability; retain current 50% normal, held 100% turbo, release/cancellation and communication-loss stopping.
S3. "con el ultrasoinco quiero hacer, que se vea la distancia" → selected "Solo mostrar distancia primero". Display real distance in centimeters; no automatic braking in this iteration. Missing/stale readings must not be represented as measured zero or simulated hardware evidence. Move sensor from UART D0/D1 to free D4 TRIG/D7 ECHO in documented wiring; no physical rewiring is performed by this task.
S4. "todavi no lo cargues en la placa ni la app". Build and test locally only; do not install, launch or upload changed software on the iPhone or Nano.

## Tasks
T1 [S1] done | route: direct | commit: c89ba0b | private remote and tag confirmed.
T2 [S2,S4] done | route: direct (user prohibits workers) | commit: 192876e | diagonal-jitter reproduction RED; 16 Swift tests, corrected simulation integration and iOS build GREEN. Physical touch validation remains explicitly undeployed.
T3 [S3,S4] done | route: direct | commit: pending local slice | sensor/telemetry host tests, Swift telemetry tests, model integration, AVR and iOS builds passed; informational distance only.
T4 [S1-S4] in_progress | route: direct | commit: pending | final regression/static checks and local evidence; no deployments. Independent verifier unavailable under no-workers instruction.

## Log
L1. Original request: "el jostick esta raro, yo creo que hay que mejorarlo para que agarre mejor las senales, o mas facil cambiarlo a las flechitas, con el ultrasoinco quiero hacer, que se vea la distancia  y si esta muy cerca que el carrito se pare solo, como un frenado automatico. haz todo eso, todavi no lo cargues en la placa ni la app, haz un checkpoint antes de hacer algo, o mas facil un repo en github"
L2. User selections: "GitHub privado (recomendado)"; "Mejorar joystick + turbo"; "Solo mostrar distancia primero". These replace the initially suggested arrows/automatic braking. Earlier instruction: "hazlo tu, no workers" remains binding.
L3. Checkpoint c89ba0b, 34 files, private remote https://github.com/Nick-2455/arduino-rc-car and tag checkpoint-before-joystick-distance confirmed before source edits. Builds/caches/user Xcode state excluded. Feature branch feat/joystick-distance is local.
L4. Engram mirror odd/joystick-distance/tasks unavailable: native memory runtime contract HTTP 404; no persistence claimed. Local document and todo remain authoritative.
L5. T2: reproduced baseline right→forward under a 0.01 diagonal perturbation. Added relative gesture acquisition and neutral/axis hysteresis. Unit suite 16/16 passed. Initial simulation assertion incorrectly called a diagonal perturbation an intentional turn; corrected the test to an intentional 0.8/-0.4 turn, then simulation integration and iOS build passed. No install/upload. Risk: item 3 (shared joystick model behavior); independent verification unavailable under no-workers instruction, tracked in T4.
L6. T3: sensor telemetry test failed before implementation (missing D frames); Swift telemetry test initially failed to compile because the new type did not exist. GREEN: exact D2/D100/D400/D-1 frames, 250 ms cadence, 25 ms timeout, watchdog expiry during timeout and timer rollover. A 10 cm measurement leaves motor motion unchanged. Existing control fixture initially crossed watchdog time during a simulated echo timeout; configured its sensor to return a valid echo, while timeout behavior stays covered separately. Legacy command host tests then passed.
L7. Swift suite/model integration, Nano compilation and iOS simulator build passed. Differential scratch script compared prior/current F/B/L/R/S/V0/V128/V255/P with D123 input: identical stdout/stderr/exit and motor output state. No upload/install/launch occurred. Ultrasonic pins in the new source are D4/D7; actual sensor remains physically unchanged until later authorization. Risk: item 3 (shared serial loop/model changes); real hardware and independent verification remain unavailable.
