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
#include "../NanoBluetoothCar/NanoBluetoothCar.ino"
static void send(Stream& port, const char* text) { port.appendInput(text); loop(); }
static void outputs(int a1, int a2, int b1, int b2) {
  assert(analogPinState[10] == a1 && analogPinState[9] == a2);
  assert(analogPinState[6] == b1 && analogPinState[5] == b2);
  assert(digitalPinState[13] == ((a1 || a2 || b1 || b2) ? HIGH : LOW));
}
int main() {
  // Keep the existing control-only timing fixture deterministic; echo timeouts
  // and watchdog expiry during sensor reads are covered in nano_distance_test.
  fakePulseDuration = 5800;
  setup();
  assert(BT.rxPin == 2 && BT.txPin == 3 && BT.baudRate == 9600);
  assert(Serial.baudRate == 9600);
  assert(Serial.output == "Nano joystick ready; motors stopped; USB/BLE 9600\r\n");
  outputs(0,0,0,0); Serial.clearOutput();
  send(BT,"F\n"); outputs(128,0,128,0);
  send(BT,"B\n"); outputs(0,128,0,128);
  send(BT,"L\n"); outputs(128,0,0,128); // A right, B left: user's existing arrangement.
  send(BT,"R\n"); outputs(0,128,128,0);
  send(BT,"S\n"); outputs(0,0,0,0);
  send(BT,"V255\n"); outputs(0,0,0,0); // Turbo alone cannot start movement.
  send(BT,"F\n"); outputs(255,0,255,0);
  send(BT,"V128\n"); outputs(128,0,128,0);
  send(BT,"V0\n"); outputs(0,0,0,0);
  send(BT,"V128\n"); outputs(0,0,0,0);
  Serial.clearOutput(); BT.clearOutput();
  send(BT,"P\n"); assert(BT.output == "PONG\n"); assert(Serial.output.empty());
  BT.clearOutput(); send(Serial,"P\r\n"); assert(Serial.output == "PONG\n");
  Serial.clearOutput(); send(BT,"V256\nV-1\nFx\n");
  assert(BT.output.empty() && Serial.output.empty()); outputs(0,0,0,0);
  send(Serial,"F"); send(BT,"\n"); outputs(0,0,0,0);
  send(Serial,"\n"); outputs(128,0,128,0);
  send(BT,"S\n"); outputs(0,0,0,0);
  fakeMillis=1000; send(BT,"F\n");
  fakeMillis=1400; send(BT,"V255\nP\nV256\n"); outputs(255,0,255,0);
  fakeMillis=1499; loop(); outputs(255,0,255,0);
  Serial.clearOutput(); fakeMillis=1500; loop(); outputs(0,0,0,0);
  assert(Serial.output == "WATCHDOG STOP\r\n");
  fakeMillis=2000; send(BT,"F\n");
  fakeMillis=2400; send(BT,"F\n");
  fakeMillis=2899; loop(); outputs(255,0,255,0);
  fakeMillis=2900; loop(); outputs(0,0,0,0);
  fakeMillis=UINT32_MAX-200UL; send(BT,"F\n");
  fakeMillis=298; loop(); outputs(255,0,255,0);
  fakeMillis=299; loop(); outputs(0,0,0,0);
  // A truncated/oversized frame must not become movement or renew the watchdog.
  send(BT,"AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA\nF\n");
  loop(); outputs(255,0,255,0);
  send(BT,"S\n"); outputs(0,0,0,0);
  std::cout << "PASS: existing pins/directions, PWM normal/turbo, STOP, UART framing, invalid input, ping, 500ms watchdog and rollover\n";
}
