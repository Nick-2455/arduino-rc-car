#include "ControlProtocol.h"

#if defined(__AVR_ATmega2560__)
constexpr uint8_t kIN1 = 22;
constexpr uint8_t kIN2 = 23;
constexpr uint8_t kIN3 = 24;
constexpr uint8_t kIN4 = 25;
constexpr uint8_t kENA = 5;
constexpr uint8_t kENB = 6;
#elif defined(__AVR_ATmega328P__)
#if defined(ARDUINO_RCCAR_HOST_TEST)
#include "../tests/SoftwareSerial.h"
#else
#include <SoftwareSerial.h>
#endif

constexpr uint8_t kIN1 = 2;
constexpr uint8_t kIN2 = 3;
constexpr uint8_t kIN3 = 4;
constexpr uint8_t kIN4 = 7;
constexpr uint8_t kENA = 5;
constexpr uint8_t kENB = 6;
constexpr uint8_t kBleRxPin = 10;
constexpr uint8_t kBleTxPin = 11;
SoftwareSerial bleSerial(kBleRxPin, kBleTxPin);
#else
#error "Arduino RC Car supports only Arduino MEGA 2560 or classic Arduino UNO"
#endif

using ArduinoRCCar::Command;
using ArduinoRCCar::CommandType;
using ArduinoRCCar::LineParser;
using ArduinoRCCar::Watchdog;

namespace {
constexpr unsigned long kBaudRate = 9600;

enum class Motion : uint8_t { stopped, forward, backward, left, right };

LineParser usbParser;
LineParser bleParser;
Watchdog watchdog;
Motion motion = Motion::stopped;
uint8_t speed = 89;

void writeMotorPins(bool in1, bool in2, bool in3, bool in4) {
  digitalWrite(kIN1, in1 ? HIGH : LOW);
  digitalWrite(kIN2, in2 ? HIGH : LOW);
  digitalWrite(kIN3, in3 ? HIGH : LOW);
  digitalWrite(kIN4, in4 ? HIGH : LOW);
}

void applySpeed() {
  analogWrite(kENA, speed);
  analogWrite(kENB, speed);
}

void stopMotors() {
  writeMotorPins(false, false, false, false);
  analogWrite(kENA, 0);
  analogWrite(kENB, 0);
  motion = Motion::stopped;
  digitalWrite(LED_BUILTIN, LOW);
  watchdog.stop();
}

void drive(Motion requested) {
  switch (requested) {
    case Motion::forward:  writeMotorPins(true, false, true, false); break;
    case Motion::backward: writeMotorPins(false, true, false, true); break;
    case Motion::left:     writeMotorPins(false, true, true, false); break;
    case Motion::right:    writeMotorPins(true, false, false, true); break;
    case Motion::stopped:  stopMotors(); return;
  }
  motion = requested;
  digitalWrite(LED_BUILTIN, HIGH);
  applySpeed();
  watchdog.markMovement(millis());
}

const char* commandName(CommandType type) {
  switch (type) {
    case CommandType::forward: return "F";
    case CommandType::backward: return "B";
    case CommandType::left: return "L";
    case CommandType::right: return "R";
    case CommandType::stop: return "S";
    case CommandType::speed: return "V";
    case CommandType::ping: return "P";
    default: return "invalid";
  }
}

void execute(const Command& command, Stream& reply, bool fromBle) {
  switch (command.type) {
    case CommandType::forward: drive(Motion::forward); break;
    case CommandType::backward: drive(Motion::backward); break;
    case CommandType::left: drive(Motion::left); break;
    case CommandType::right: drive(Motion::right); break;
    case CommandType::stop: stopMotors(); break;
    case CommandType::speed:
      speed = command.speed;
      if (motion != Motion::stopped) applySpeed();
      break;
    case CommandType::ping:
      // Protocol replies use LF exactly; println() emits CRLF on Arduino streams.
      reply.print(F("PONG\n"));
      break;
    case CommandType::invalid:
      return;
  }

  Serial.print(fromBle ? F("BLE ") : F("USB "));
  Serial.print(commandName(command.type));
  if (command.type == CommandType::speed) {
    Serial.print(F(" speed="));
    Serial.print(speed);
  }
  if (command.type == CommandType::ping) Serial.print(F(" -> PONG"));
  Serial.println();
}

void poll(Stream& input, LineParser& parser, bool fromBle) {
  Command command;
  while (input.available() > 0) {
    if (parser.feed(static_cast<uint8_t>(input.read()), command)) {
      execute(command, input, fromBle);
    }
  }
}
}  // namespace

void setup() {
  pinMode(LED_BUILTIN, OUTPUT);
  digitalWrite(LED_BUILTIN, LOW);
  pinMode(kIN1, OUTPUT);
  pinMode(kIN2, OUTPUT);
  pinMode(kIN3, OUTPUT);
  pinMode(kIN4, OUTPUT);
  pinMode(kENA, OUTPUT);
  pinMode(kENB, OUTPUT);
  stopMotors();

  Serial.begin(kBaudRate);
#if defined(__AVR_ATmega2560__)
  Serial1.begin(kBaudRate);
  Serial.println(F("Arduino RC Car MEGA ready; motors stopped; USB and Serial1 at 9600"));
#else
  bleSerial.begin(kBaudRate);
  Serial.println(F("Arduino RC Car UNO ready; motors stopped; USB and SoftwareSerial at 9600"));
#endif
}

void loop() {
  poll(Serial, usbParser, false);
#if defined(__AVR_ATmega2560__)
  poll(Serial1, bleParser, true);
#else
  poll(bleSerial, bleParser, true);
#endif
  if (watchdog.expired(millis())) {
    stopMotors();
    Serial.println(F("WATCHDOG STOP"));
  }
}
