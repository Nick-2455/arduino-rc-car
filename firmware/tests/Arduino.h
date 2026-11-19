#pragma once

#include <cstdint>
#include <string>
#include <vector>

using byte = uint8_t;

#define F(text) text
#define HIGH 0x1
#define LOW 0x0
#define OUTPUT 0x1
#define INPUT 0x0
#define LED_BUILTIN 13

class FakeStream {
 public:
  void begin(unsigned long value) { baudRate = value; }

  int available() const { return static_cast<int>(input_.size() - readIndex_); }
  int read() { return available() > 0 ? input_[readIndex_++] : -1; }

  void appendInput(const std::string& text) {
    input_.insert(input_.end(), text.begin(), text.end());
  }

  void clearOutput() { output.clear(); }

  void print(const char* value) { output += value; }
  void print(char value) { output += value; }
  void print(unsigned char value) { output += std::to_string(value); }
  void print(int value) { output += std::to_string(value); }
  void print(unsigned long value) { output += std::to_string(value); }
  void println() { output += "\r\n"; }
  void println(const char* value) {
    print(value);
    println();
  }

  std::string output;
  unsigned long baudRate = 0;

 private:
  std::vector<uint8_t> input_;
  size_t readIndex_ = 0;
};

using Stream = FakeStream;

extern FakeStream Serial;
extern FakeStream Serial1;
extern uint8_t digitalPinState[256];
extern uint8_t analogPinState[256];
extern unsigned long fakeMillis;

inline void pinMode(uint8_t, uint8_t) {}
inline void digitalWrite(uint8_t pin, uint8_t value) { digitalPinState[pin] = value; }
inline void analogWrite(uint8_t pin, uint8_t value) { analogPinState[pin] = value; }
inline unsigned long millis() { return fakeMillis; }

// Bounded ultrasonic input shim. A missing echo consumes the requested timeout.
inline unsigned long fakePulseDuration = 0;
inline unsigned long fakePulseTimeout = 0;
inline uint8_t fakePulsePin = 0;
inline uint8_t fakePulseLevel = 0;
inline void delayMicroseconds(unsigned int) {}
inline unsigned long pulseIn(uint8_t pin, uint8_t level, unsigned long timeout) {
  fakePulsePin = pin;
  fakePulseLevel = level;
  fakePulseTimeout = timeout;
  if (fakePulseDuration == 0) fakeMillis += (timeout + 999) / 1000;
  return fakePulseDuration;
}
