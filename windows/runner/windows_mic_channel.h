#ifndef RUNNER_WINDOWS_MIC_CHANNEL_H_
#define RUNNER_WINDOWS_MIC_CHANNEL_H_

#include <flutter/binary_messenger.h>
#include <flutter/encodable_value.h>
#include <flutter/method_channel.h>

#include <memory>

class WindowsMicChannel {
 public:
  explicit WindowsMicChannel(flutter::BinaryMessenger* messenger);
  ~WindowsMicChannel();

  WindowsMicChannel(const WindowsMicChannel&) = delete;
  WindowsMicChannel& operator=(const WindowsMicChannel&) = delete;

 private:
  void HandleMethodCall(
      const flutter::MethodCall<flutter::EncodableValue>& call,
      std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>> result);

  std::unique_ptr<flutter::MethodChannel<flutter::EncodableValue>> channel_;
};

#endif  // RUNNER_WINDOWS_MIC_CHANNEL_H_
