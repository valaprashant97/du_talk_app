#include "windows_mic_channel.h"

#include <flutter/standard_method_codec.h>

#include <windows.h>
#include <endpointvolume.h>
#include <mmdeviceapi.h>

#include <string>

namespace {

constexpr wchar_t kMicConsentStoreSubKey[] =
    L"SOFTWARE\\Microsoft\\Windows\\CurrentVersion\\CapabilityAccessManager\\"
    L"ConsentStore\\microphone";

constexpr wchar_t kMicConsentStoreNonPackagedSubKey[] =
    L"SOFTWARE\\Microsoft\\Windows\\CurrentVersion\\CapabilityAccessManager\\"
    L"ConsentStore\\microphone\\NonPackaged";

bool IsConsentValueDenied(HKEY root_key, const wchar_t* sub_key) {
  wchar_t buffer[64] = {};
  DWORD buffer_size = sizeof(buffer);
  const LONG status = RegGetValueW(root_key, sub_key, L"Value", RRF_RT_REG_SZ,
                                   nullptr, buffer, &buffer_size);
  if (status != ERROR_SUCCESS) {
    return false;
  }
  return _wcsicmp(buffer, L"Deny") == 0;
}

bool IsMicrophonePrivacyDenied() {
  if (IsConsentValueDenied(HKEY_LOCAL_MACHINE, kMicConsentStoreSubKey)) {
    return true;
  }
  if (IsConsentValueDenied(HKEY_CURRENT_USER, kMicConsentStoreSubKey)) {
    return true;
  }
  if (IsConsentValueDenied(HKEY_CURRENT_USER,
                           kMicConsentStoreNonPackagedSubKey)) {
    return true;
  }
  return false;
}

struct MicStatusResult {
  bool available;
  std::string reason;
};

MicStatusResult QueryMicrophoneStatus() {
  if (IsMicrophonePrivacyDenied()) {
    return {false, "permission_denied"};
  }

  const HRESULT co_hr = CoInitializeEx(nullptr, COINIT_APARTMENTTHREADED);
  const bool should_uninit = (co_hr == S_OK || co_hr == S_FALSE);

  IMMDeviceEnumerator* enumerator = nullptr;
  IMMDevice* device = nullptr;
  IAudioEndpointVolume* endpoint_volume = nullptr;

  MicStatusResult status = {true, "ok"};

  HRESULT hr = CoCreateInstance(__uuidof(MMDeviceEnumerator), nullptr,
                                CLSCTX_ALL, IID_PPV_ARGS(&enumerator));
  if (FAILED(hr) || enumerator == nullptr) {
    status = {false, "no_device"};
  } else {
    // Match record_windows default capture endpoint role (eMultimedia).
    hr = enumerator->GetDefaultAudioEndpoint(eCapture, eMultimedia, &device);
    if (FAILED(hr) || device == nullptr) {
      status = {false, "no_device"};
    } else {
      DWORD device_state = 0;
      if (SUCCEEDED(device->GetState(&device_state)) &&
          device_state != DEVICE_STATE_ACTIVE) {
        status = {false, "no_device"};
      } else {
        hr = device->Activate(__uuidof(IAudioEndpointVolume), CLSCTX_ALL,
                              nullptr,
                              reinterpret_cast<void**>(&endpoint_volume));
        if (SUCCEEDED(hr) && endpoint_volume != nullptr) {
          BOOL is_muted = FALSE;
          if (SUCCEEDED(endpoint_volume->GetMute(&is_muted)) &&
              is_muted == TRUE) {
            status = {false, "muted"};
          }
        }
      }
    }
  }

  if (endpoint_volume != nullptr) {
    endpoint_volume->Release();
  }
  if (device != nullptr) {
    device->Release();
  }
  if (enumerator != nullptr) {
    enumerator->Release();
  }
  if (should_uninit) {
    CoUninitialize();
  }

  return status;
}

}  // namespace

WindowsMicChannel::WindowsMicChannel(flutter::BinaryMessenger* messenger) {
  channel_ = std::make_unique<flutter::MethodChannel<flutter::EncodableValue>>(
      messenger, "com.dutalk/microphone_status",
      &flutter::StandardMethodCodec::GetInstance());

  channel_->SetMethodCallHandler(
      [this](const flutter::MethodCall<flutter::EncodableValue>& call,
             std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>>
                 result) { HandleMethodCall(call, std::move(result)); });
}

WindowsMicChannel::~WindowsMicChannel() {
  if (channel_) {
    channel_->SetMethodCallHandler(nullptr);
  }
}

void WindowsMicChannel::HandleMethodCall(
    const flutter::MethodCall<flutter::EncodableValue>& call,
    std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>> result) {
  if (call.method_name() == "checkMicrophoneStatus") {
    const MicStatusResult status = QueryMicrophoneStatus();
    flutter::EncodableMap payload;
    payload[flutter::EncodableValue("available")] =
        flutter::EncodableValue(status.available);
    payload[flutter::EncodableValue("reason")] =
        flutter::EncodableValue(status.reason);
    result->Success(flutter::EncodableValue(payload));
    return;
  }

  result->NotImplemented();
}
