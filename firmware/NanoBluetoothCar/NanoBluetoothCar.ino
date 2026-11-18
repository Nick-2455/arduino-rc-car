#include <Arduino.h>
#include "ControlProtocol.h"
#if !defined(__AVR_ATmega328P__)
#error "Select a classic ATmega328P Nano, not Nano Every, ESP32, or Nano 33"
#endif
#if defined(ARDUINO_RCCAR_HOST_TEST)
#include "../tests/SoftwareSerial.h"
#else
#include <SoftwareSerial.h>
#endif

// Existing chassis wiring: motor A is right, B is left. All inputs support PWM.
// No separate ENA/ENB pins exist on L9110S.
constexpr uint8_t kA1 = 10;
constexpr uint8_t kA2 = 9;
constexpr uint8_t kB1 = 6;
constexpr uint8_t kB2 = 5;
SoftwareSerial BT(2, 3);  // RX from BLE TX; TX through divider to BLE RX.

namespace {
using ArduinoRCCar::Command;
using ArduinoRCCar::CommandType;
using ArduinoRCCar::LineParser;
using ArduinoRCCar::Watchdog;
LineParser usbParser;
LineParser bleParser;
Watchdog watchdog;
CommandType motion = CommandType::stop;
uint8_t speed = 128;

void zeroOutputs() {
  analogWrite(kA1, 0);
  analogWrite(kA2, 0);
  analogWrite(kB1, 0);
  analogWrite(kB2, 0);
}

void stopMotors() {
  zeroOutputs();
  digitalWrite(LED_BUILTIN, LOW);
  motion = CommandType::stop;
  watchdog.stop();
}

void applyMotion() {
  // Clear both inputs before selecting a direction; never drive both high.
  zeroOutputs();
  if (speed == 0 || motion == CommandType::stop) {
    digitalWrite(LED_BUILTIN, LOW);
    return;
  }
  const bool aForward = motion == CommandType::forward || motion == CommandType::left;
  const bool bForward = motion == CommandType::forward || motion == CommandType::right;
  analogWrite(aForward ? kA1 : kA2, speed);
  analogWrite(bForward ? kB1 : kB2, speed);
  digitalWrite(LED_BUILTIN, HIGH);
}

void execute(const Command& command, Stream& reply) {
  switch (command.type) {
    case CommandType::forward:
    case CommandType::backward:
    case CommandType::left:
    case CommandType::right:
      if (speed == 0) { stopMotors(); break; }
      motion = command.type;
      applyMotion();
      watchdog.markMovement(millis());
      break;
    case CommandType::stop:
      stopMotors();
      break;
    case CommandType::speed:
      speed = command.speed;
      if (speed == 0) stopMotors();
      else applyMotion(); // A speed change does not renew the watchdog.
      break;
    case CommandType::ping:
      reply.print(F("PONG\n"));
      break;
    case CommandType::invalid:
      break;
  }
}

void poll(Stream& port, LineParser& parser) {
  Command command;
  // Bound input processing so junk traffic cannot starve the motor watchdog.
  for (uint8_t count = 0; count < 32 && port.available() > 0; ++count) {
    if (parser.feed(static_cast<uint8_t>(port.read()), command)) execute(command, port);
  }
}
}  // namespace

void setup() {
  // Start with inputs low. Physical pull-downs are still needed during reset.
  digitalWrite(kA1, LOW); pinMode(kA1, OUTPUT);
  digitalWrite(kA2, LOW); pinMode(kA2, OUTPUT);
  digitalWrite(kB1, LOW); pinMode(kB1, OUTPUT);
  digitalWrite(kB2, LOW); pinMode(kB2, OUTPUT);
  pinMode(LED_BUILTIN, OUTPUT);
  stopMotors();
  Serial.begin(9600);
  BT.begin(9600);
  Serial.println(F("Nano joystick ready; motors stopped; USB/BLE 9600"));
}

void loop() {
  if (watchdog.expired(millis())) {
    stopMotors();
    Serial.println(F("WATCHDOG STOP"));
  }
  poll(Serial, usbParser);
  poll(BT, bleParser);
}
