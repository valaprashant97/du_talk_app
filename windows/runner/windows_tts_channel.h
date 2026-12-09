#ifndef RUNNER_WINDOWS_TTS_CHANNEL_H_
#define RUNNER_WINDOWS_TTS_CHANNEL_H_

#include <flutter/binary_messenger.h>
#include <flutter/encodable_value.h>
#include <flutter/method_channel.h>
#include <windows.h>

#include <atomic>
#include <memory>
#include <mutex>
#include <queue>
#include <string>

// Custom window message used to marshal TTS callbacks onto the Flutter UI thread.
constexpr UINT kWindowsTtsEventMessage = WM_APP + 101;

class WindowsTtsChannel {
 public:
  WindowsTtsChannel(flutter::BinaryMessenger* messenger, HWND hwnd);
  ~WindowsTtsChannel();

  // Processes queued TTS events on the UI thread when kWindowsTtsEventMessage arrives.
  void ProcessPendingEvents();

 private:
  struct PendingEvent {
    std::string method;
    flutter::EncodableValue args;
  };

  class Impl;
  std::unique_ptr<Impl> impl_;

  void HandleMethodCall(
      const flutter::MethodCall<flutter::EncodableValue>& call,
      std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>> result);

  void EnqueueUiEvent(const std::string& method, flutter::EncodableValue args);

  std::unique_ptr<flutter::MethodChannel<flutter::EncodableValue>> channel_;
  HWND hwnd_;
  std::mutex queue_mutex_;
  std::queue<PendingEvent> event_queue_;
};

#endif  // RUNNER_WINDOWS_TTS_CHANNEL_H_
