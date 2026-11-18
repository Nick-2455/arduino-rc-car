#pragma once

#include <stddef.h>
#include <stdint.h>

namespace ArduinoRCCar {

enum class CommandType : uint8_t {
  invalid,
  forward,
  backward,
  left,
  right,
  stop,
  speed,
  ping,
};

struct Command {
  CommandType type = CommandType::invalid;
  uint8_t speed = 0;
};

// Fixed-size, ASCII-only line parser. Invalid frames are discarded through LF.
class LineParser {
 public:
  bool feed(uint8_t byte, Command& command) {
    if (byte == '\n') {
      const bool valid = !dropping_ && parse(command);
      reset();
      return valid;
    }
    if (dropping_) return false;
    if ((byte < 0x20 && byte != '\r') || byte > 0x7f || length_ == kMaxLine) {
      dropping_ = true;
      length_ = 0;
      return false;
    }
    buffer_[length_++] = static_cast<char>(byte);
    return false;
  }

 private:
  static constexpr size_t kMaxLine = 16;
  char buffer_[kMaxLine]{};
  size_t length_ = 0;
  bool dropping_ = false;

  void reset() {
    length_ = 0;
    dropping_ = false;
  }

  bool parse(Command& command) const {
    size_t length = length_;
    if (length > 0 && buffer_[length - 1] == '\r') --length;
    if (length == 1) {
      switch (buffer_[0]) {
        case 'F': command.type = CommandType::forward; return true;
        case 'B': command.type = CommandType::backward; return true;
        case 'L': command.type = CommandType::left; return true;
        case 'R': command.type = CommandType::right; return true;
        case 'S': command.type = CommandType::stop; return true;
        case 'P': command.type = CommandType::ping; return true;
        default: return false;
      }
    }
    if (length < 2 || length > 4 || buffer_[0] != 'V') return false;
    uint16_t value = 0;
    for (size_t index = 1; index < length; ++index) {
      const char character = buffer_[index];
      if (character < '0' || character > '9') return false;
      value = static_cast<uint16_t>(value * 10 + (character - '0'));
      if (value > 255) return false;
    }
    command.type = CommandType::speed;
    command.speed = static_cast<uint8_t>(value);
    return true;
  }
};

class Watchdog {
 public:
  void markMovement(uint32_t now) {
    active_ = true;
    lastMovement_ = now;
  }

  void stop() { active_ = false; }

  bool expired(uint32_t now) const {
    return active_ && static_cast<uint32_t>(now - lastMovement_) >= kTimeoutMs;
  }

 private:
  static constexpr uint32_t kTimeoutMs = 500;
  uint32_t lastMovement_ = 0;
  bool active_ = false;
};

}  // namespace ArduinoRCCar
