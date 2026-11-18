#pragma once

#include "Arduino.h"

class SoftwareSerial : public FakeStream {
 public:
  SoftwareSerial(uint8_t receivePin, uint8_t transmitPin)
      : rxPin(receivePin), txPin(transmitPin) {}

  uint8_t rxPin;
  uint8_t txPin;
};
