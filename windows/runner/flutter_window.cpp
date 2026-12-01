#include "flutter_window.h"

#include <optional>

#include <flutter/standard_method_codec.h>

#include "flutter/generated_plugin_registrant.h"

FlutterWindow::FlutterWindow(const flutter::DartProject& project)
    : project_(project) {}

FlutterWindow::~FlutterWindow() {}

bool FlutterWindow::OnCreate() {
  if (!Win32Window::OnCreate()) {
    return false;
  }

  RECT frame = GetClientArea();

  // The size here must match the window dimensions to avoid unnecessary surface
  // creation / destruction in the startup path.
  flutter_controller_ = std::make_unique<flutter::FlutterViewController>(
      frame.right - frame.left, frame.bottom - frame.top, project_);
  // Ensure that basic setup of the controller was successful.
  if (!flutter_controller_->engine() || !flutter_controller_->view()) {
    return false;
  }
  RegisterPlugins(flutter_controller_->engine());
  SetupVoiceTypingChannel();
  SetChildContent(flutter_controller_->view()->GetNativeWindow());

  flutter_controller_->engine()->SetNextFrameCallback([&]() {
    this->Show();
  });

  // Flutter can complete the first frame before the "show window" callback is
  // registered. The following call ensures a frame is pending to ensure the
  // window is shown. It is a no-op if the first frame hasn't completed yet.
  flutter_controller_->ForceRedraw();

  return true;
}

void FlutterWindow::SetupVoiceTypingChannel() {
  voice_typing_channel_ =
      std::make_unique<flutter::MethodChannel<flutter::EncodableValue>>(
          flutter_controller_->engine()->messenger(),
          "com.dutalk.app/voice_typing",
          &flutter::StandardMethodCodec::GetInstance());

  voice_typing_channel_->SetMethodCallHandler(
      [this](const flutter::MethodCall<flutter::EncodableValue>& call,
             std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>>
                 result) {
        if (call.method_name() == "triggerVoiceTyping") {
          const bool ok = TriggerWindowsVoiceTyping();
          if (ok) {
            result->Success(flutter::EncodableValue(true));
          } else {
            result->Error("SEND_INPUT_FAILED",
                          "Failed to send Win+H shortcut to Windows.");
          }
          return;
        }
        result->NotImplemented();
      });
}

bool FlutterWindow::TriggerWindowsVoiceTyping() {
  HWND top_hwnd = GetHandle();
  if (top_hwnd != nullptr) {
    SetForegroundWindow(top_hwnd);
  }
  if (flutter_controller_ && flutter_controller_->view()) {
    HWND view_hwnd = flutter_controller_->view()->GetNativeWindow();
    if (view_hwnd != nullptr) {
      SetFocus(view_hwnd);
    }
  }

  INPUT inputs[4] = {};

  inputs[0].type = INPUT_KEYBOARD;
  inputs[0].ki.wVk = VK_LWIN;
  inputs[0].ki.dwFlags = KEYEVENTF_EXTENDEDKEY;

  inputs[1].type = INPUT_KEYBOARD;
  inputs[1].ki.wVk = 'H';

  inputs[2].type = INPUT_KEYBOARD;
  inputs[2].ki.wVk = 'H';
  inputs[2].ki.dwFlags = KEYEVENTF_KEYUP;

  inputs[3].type = INPUT_KEYBOARD;
  inputs[3].ki.wVk = VK_LWIN;
  inputs[3].ki.dwFlags = KEYEVENTF_EXTENDEDKEY | KEYEVENTF_KEYUP;

  const UINT sent = SendInput(ARRAYSIZE(inputs), inputs, sizeof(INPUT));
  return sent == ARRAYSIZE(inputs);
}

void FlutterWindow::OnDestroy() {
  voice_typing_channel_ = nullptr;
  if (flutter_controller_) {
    flutter_controller_ = nullptr;
  }

  Win32Window::OnDestroy();
}

LRESULT
FlutterWindow::MessageHandler(HWND hwnd, UINT const message,
                              WPARAM const wparam,
                              LPARAM const lparam) noexcept {
  // Give Flutter, including plugins, an opportunity to handle window messages.
  if (flutter_controller_) {
    std::optional<LRESULT> result =
        flutter_controller_->HandleTopLevelWindowProc(hwnd, message, wparam,
                                                      lparam);
    if (result) {
      return *result;
    }
  }

  switch (message) {
    case WM_FONTCHANGE:
      flutter_controller_->engine()->ReloadSystemFonts();
      break;
  }

  return Win32Window::MessageHandler(hwnd, message, wparam, lparam);
}
