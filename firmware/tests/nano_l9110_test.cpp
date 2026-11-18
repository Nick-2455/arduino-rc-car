#include "Arduino.h"
#include <cassert>
#include <iostream>

FakeStream Serial;
FakeStream Serial1;
uint8_t digitalPinState[256]{};
uint8_t analogPinState[256]{};
unsigned long fakeMillis = 0;
#define ARDUINO_RCCAR_HOST_TEST
#define __AVR_ATmega328P__
#include "../NanoL9110/NanoL9110.ino"

static void outputs(int a1, int a2, int b1, int b2) {
  assert(analogPinState[3] == a1 && analogPinState[5] == a2);
  assert(analogPinState[6] == b1 && analogPinState[9] == b2);
  assert(digitalPinState[13] == ((a1 || a2 || b1 || b2) ? HIGH : LOW));
}
static void send(Stream& port, const char* command) {
  port.appendInput(command);
  loop();
}
int main() {
  setup();
  assert(Serial.baudRate == 9600 && bleSerial.baudRate == 9600);
  assert(bleSerial.rxPin == 10 && bleSerial.txPin == 11);
  assert(Serial.output == "Nano L9110 ready; motors stopped; USB/BLE 9600\r\n");
  outputs(0, 0, 0, 0);
  Serial.clearOutput();
  send(Serial, "P\n");
  assert(Serial.output == "PONG\n");
  assert(bleSerial.output.empty());
  Serial.clearOutput();
  send(bleSerial, "P\r\n");
  assert(bleSerial.output == "PONG\n" && Serial.output.empty());
  bleSerial.clearOutput();

  // Each UART owns its framing. A fragment on USB cannot finish on BLE.
  send(Serial, "F"); send(bleSerial, "\n"); outputs(0, 0, 0, 0);
  send(Serial, "\n"); outputs(89, 0, 89, 0);
  send(bleSerial, "B\n"); outputs(0, 89, 0, 89);
  send(Serial, "L\n"); outputs(0, 89, 89, 0);
  send(bleSerial, "R\n"); outputs(89, 0, 0, 89);
  send(Serial, "S\n"); outputs(0, 0, 0, 0);

  send(Serial, "V255\n"); outputs(0, 0, 0, 0);
  send(Serial, "F\n"); outputs(255, 0, 255, 0);
  send(Serial, "V0\n"); outputs(0, 0, 0, 0);
  send(Serial, "V80\n"); outputs(0, 0, 0, 0); // Speed alone never restarts.
  send(bleSerial, "F\n"); outputs(80, 0, 80, 0);

  Serial.clearOutput(); bleSerial.clearOutput();
  send(Serial, "V256\nV-1\nFx\n"); outputs(80, 0, 80, 0);
  assert(Serial.output.empty() && bleSerial.output.empty());
  send(Serial, "B\n"); outputs(0, 80, 0, 80); // Invalid speed did not change PWM.
  send(Serial, "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA\n");
  loop(); outputs(0, 80, 0, 80);
  send(Serial, "S\n"); outputs(0, 0, 0, 0);

  fakeMillis = 1000; send(bleSerial, "F\n");
  fakeMillis = 1400; send(Serial, "V90\nP\ninvalid\n");
  outputs(90, 0, 90, 0);
  fakeMillis = 1499; loop(); outputs(90, 0, 90, 0);
  Serial.clearOutput(); fakeMillis = 1500; loop(); outputs(0, 0, 0, 0);
  assert(Serial.output == "WATCHDOG STOP\r\n");
  fakeMillis = 2000; send(bleSerial, "F\n");
  fakeMillis = 2400; send(bleSerial, "F\n");
  fakeMillis = 2899; loop(); outputs(90, 0, 90, 0);
  fakeMillis = 2900; loop(); outputs(0, 0, 0, 0);

  // Timer rollover still expires after 500 ms.
  fakeMillis = UINT32_MAX - 200UL; send(Serial, "F\n");
  fakeMillis = 298; loop(); outputs(90, 0, 90, 0);
  fakeMillis = 299; loop(); outputs(0, 0, 0, 0);
  std::cout << "PASS: Nano wiring, both UARTs, F/B/L/R/S/P/V, framing, invalid input, watchdog and rollover\n";
}
