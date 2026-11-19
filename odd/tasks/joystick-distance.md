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
T2 [S2,S4] in_progress | route: direct (user prohibits workers) | commit: pending | reproduce unstable direction transitions with tests, improve joystick and verify.
T3 [S3,S4] pending | route: direct | commit: pending | bounded ultrasonic acquisition, telemetry framing, distance display and tests/docs.
T4 [S1-S4] pending | route: direct | commit: pending | focused/suite builds and checks; local commits, no deployments. Independent verifier unavailable under no-workers instruction.

## Log
L1. Original request: "el jostick esta raro, yo creo que hay que mejorarlo para que agarre mejor las senales, o mas facil cambiarlo a las flechitas, con el ultrasoinco quiero hacer, que se vea la distancia  y si esta muy cerca que el carrito se pare solo, como un frenado automatico. haz todo eso, todavi no lo cargues en la placa ni la app, haz un checkpoint antes de hacer algo, o mas facil un repo en github"
L2. User selections: "GitHub privado (recomendado)"; "Mejorar joystick + turbo"; "Solo mostrar distancia primero". These replace the initially suggested arrows/automatic braking. Earlier instruction: "hazlo tu, no workers" remains binding.
L3. Checkpoint c89ba0b, 34 files, private remote https://github.com/Nick-2455/arduino-rc-car and tag checkpoint-before-joystick-distance confirmed before source edits. Builds/caches/user Xcode state excluded. Feature branch feat/joystick-distance is local.
L4. Engram mirror odd/joystick-distance/tasks unavailable: native memory runtime contract HTTP 404; no persistence claimed. Local document and todo remain authoritative.
