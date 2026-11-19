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
static void clearLogs() { Serial.clearOutput(); BT.clearOutput(); }
static void frameAt(unsigned long now, unsigned long duration, const char* expected) {
  clearLogs(); fakeMillis=now; fakePulseDuration=duration; loop();
  assert(Serial.output==expected && BT.output==expected);
  assert(fakePulsePin==7 && fakePulseLevel==HIGH && fakePulseTimeout==25000);
}
int main() {
  setup(); clearLogs(); fakePulseDuration=5800;
  fakeMillis=249; loop(); assert(Serial.output.empty() && BT.output.empty());
  frameAt(250,5800,"D100\n");
  frameAt(500,116,"D2\n");
  frameAt(750,23200,"D400\n");
  frameAt(1000,58,"D-1\n");
  frameAt(1250,23258,"D-1\n");
  frameAt(1500,0,"D-1\n"); assert(fakeMillis==1525);
  // A close obstacle is display-only, not an unrequested brake.
  fakeMillis=1600; BT.appendInput("F\n"); loop();
  frameAt(1750,580,"D10\n");
  assert(analogPinState[10]==128 && analogPinState[6]==128);
  // Sensor sampling at 2099 ms blocks at most 25 ms; recheck watchdog afterward.
  fakeMillis=2099; fakePulseDuration=0; clearLogs(); loop();
  assert(fakeMillis==2124);
  assert(analogPinState[10]==0 && analogPinState[9]==0);
  assert(analogPinState[6]==0 && analogPinState[5]==0);
  assert(Serial.output=="WATCHDOG STOP\r\nD-1\n" && BT.output=="D-1\n");
  // Distance sampling handles millis rollover and cannot flood at wrap.
  frameAt(UINT32_MAX-100UL,5800,"D100\n");
  clearLogs(); fakeMillis=100; loop(); assert(Serial.output.empty() && BT.output.empty());
  frameAt(149,5800,"D100\n");
  std::cout << "PASS: distance bounds, exact telemetry, 250ms cadence, bounded echo wait, watchdog, no braking and rollover\n";
}
