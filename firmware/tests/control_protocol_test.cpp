#include "Arduino.h"

#define ARDUINO_RCCAR_HOST_TEST
#if !defined(__AVR_ATmega2560__) && !defined(__AVR_ATmega328P__)
#define __AVR_ATmega2560__
#endif

#include <cassert>
#include <cstdint>
#include <initializer_list>
#include <string>

FakeStream Serial;
FakeStream Serial1;
uint8_t digitalPinState[256]{};
uint8_t analogPinState[256]{};
unsigned long fakeMillis = 0;

#include "../ArduinoRCCar/ArduinoRCCar.ino"

using namespace ArduinoRCCar;

static bool feed(LineParser& parser, std::initializer_list<uint8_t> bytes, Command& command) {
  bool received = false;
  for (uint8_t byte : bytes) {
    if (parser.feed(byte, command)) {
      assert(!received);
      received = true;
    }
  }
  return received;
}

static void assertMotors(bool in1, bool in2, bool in3, bool in4, uint8_t pwm) {
  assert(digitalPinState[kIN1] == (in1 ? HIGH : LOW));
  assert(digitalPinState[kIN2] == (in2 ? HIGH : LOW));
  assert(digitalPinState[kIN3] == (in3 ? HIGH : LOW));
  assert(digitalPinState[kIN4] == (in4 ? HIGH : LOW));
  assert(analogPinState[kENA] == pwm && analogPinState[kENB] == pwm);
  // The built-in LED mirrors active direction, not PWM magnitude.
  assert(digitalPinState[LED_BUILTIN] == ((in1 || in2 || in3 || in4) ? HIGH : LOW));
}

int main() {
  LineParser parser;
  Command command;

  assert(!feed(parser, {'F'}, command));
  assert(feed(parser, {'\n'}, command));
  assert(command.type == CommandType::forward);

  assert(feed(parser, {'V', '2', '5', '5', '\n'}, command));
  assert(command.type == CommandType::speed && command.speed == 255);
  assert(feed(parser, {'P', '\r', '\n'}, command));
  assert(command.type == CommandType::ping);

  // Invalid, overlong, and non-ASCII lines must produce no command.
  assert(!feed(parser, {'V', '2', '5', '6', '\n'}, command));
  assert(!feed(parser, {'F', 'x', '\n'}, command));
  for (int i = 0; i < 40; ++i) assert(!feed(parser, {'A'}, command));
  assert(!feed(parser, {'\n'}, command));
  assert(!feed(parser, {'B', 0x80, '\n'}, command));

  Watchdog watchdog;
  assert(!watchdog.expired(0));
  watchdog.markMovement(100);
  assert(!watchdog.expired(599));
  assert(watchdog.expired(600));
  watchdog.stop();
  assert(!watchdog.expired(900));

  // V and P are valid protocol commands, but do not extend motor motion.
  watchdog.markMovement(1'000);
  assert(!watchdog.expired(1'499));
  assert(watchdog.expired(1'500));

  // Unsigned subtraction makes the 500 ms window safe across millis() rollover.
  watchdog.markMovement(UINT32_MAX - 200);
  assert(!watchdog.expired(150));
  assert(watchdog.expired(299));

  // Exercise the real sketch through Arduino-compatible public stream and GPIO stubs.
  setup();
  assert(Serial.baudRate == 9600);
#if defined(__AVR_ATmega2560__)
  FakeStream& ble = Serial1;
  assert(kIN1 == 22 && kIN2 == 23 && kIN3 == 24 && kIN4 == 25);
  assert(Serial.output == "Arduino RC Car MEGA ready; motors stopped; USB and Serial1 at 9600\r\n");
#elif defined(__AVR_ATmega328P__)
  SoftwareSerial& ble = bleSerial;
  assert(ble.rxPin == 10 && ble.txPin == 11 && ble.baudRate == 9600);
  assert(kIN1 == 2 && kIN2 == 3 && kIN3 == 4 && kIN4 == 7);
  assert(Serial.output == "Arduino RC Car UNO ready; motors stopped; USB and SoftwareSerial at 9600\r\n");
#else
#error "Host tests require an ATmega2560 or ATmega328P board macro"
#endif
  assert(motion == Motion::stopped);
  assertMotors(false, false, false, false, 0);

  // USB and BLE line framing is independent.
  Serial.clearOutput();
  ble.clearOutput();
  Serial.appendInput("F");
  ble.appendInput("\n");
  loop();
  assert(motion == Motion::stopped);
  Serial.appendInput("\n");
  fakeMillis = 100;
  loop();
  assert(motion == Motion::forward);
  assertMotors(true, false, true, false, 89);

  fakeMillis = 200;
  ble.appendInput("B\n");
  loop();
  assert(motion == Motion::backward);
  assertMotors(false, true, false, true, 89);

  fakeMillis = 300;
  Serial.appendInput("L\n");
  loop();
  assert(motion == Motion::left);
  assertMotors(false, true, true, false, 89);

  fakeMillis = 400;
  ble.appendInput("R\n");
  loop();
  assert(motion == Motion::right);
  assertMotors(true, false, false, true, 89);

  fakeMillis = 500;
  Serial.appendInput("S\n");
  loop();
  assert(motion == Motion::stopped);
  assertMotors(false, false, false, false, 0);

  fakeMillis = 1'000;
  Serial.appendInput("F\n");
  loop();
  assert(motion == Motion::forward);

  // Only valid movement commands refresh the 500 ms watchdog.
  fakeMillis = 1'100;
  Serial.appendInput("V80\n");
  loop();
  assert(speed == 80 && motion == Motion::forward);
  assertMotors(true, false, true, false, 80);

  Serial.clearOutput();
  ble.clearOutput();
  fakeMillis = 1'200;
  Serial.appendInput("P\n");
  loop();
  assert(Serial.output == "PONG\nUSB P -> PONG\r\n");
  assert(ble.output.empty() && motion == Motion::forward);

  Serial.clearOutput();
  ble.clearOutput();
  fakeMillis = 1'300;
  ble.appendInput("P\n");
  loop();
  assert(ble.output == "PONG\n");
  assert(Serial.output == "BLE P -> PONG\r\n");
  assert(motion == Motion::forward);

  Serial.clearOutput();
  fakeMillis = 1'400;
  Serial.appendInput("V256\nFx\n");
  loop();
  assert(Serial.output.empty());
  assert(speed == 80 && motion == Motion::forward);

  fakeMillis = 1'499;
  loop();
  assert(motion == Motion::forward);
  assertMotors(true, false, true, false, 80);
  fakeMillis = 1'500;
  loop();
  assert(motion == Motion::stopped);
  assertMotors(false, false, false, false, 0);

  fakeMillis = 1'600;
  ble.appendInput("F\n");
  loop();
  assert(motion == Motion::forward);
  fakeMillis = 1'601;
  ble.appendInput("S\n");
  loop();
  assert(motion == Motion::stopped);
  assertMotors(false, false, false, false, 0);
}
