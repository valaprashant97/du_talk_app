#include "windows_tts_channel.h"

#include <flutter/standard_method_codec.h>

#include <winrt/Windows.Foundation.Collections.h>
#include <winrt/Windows.Foundation.h>
#include <winrt/Windows.Media.Core.h>
#include <winrt/Windows.Media.Playback.h>
#include <winrt/Windows.Media.SpeechSynthesis.h>
#include <winrt/Windows.Storage.Streams.h>

#include <algorithm>
#include <cctype>
#include <unordered_set>
#include <vector>

using namespace winrt;
using namespace Windows::Foundation;
using namespace Windows::Foundation::Collections;
using namespace Windows::Media::Core;
using namespace Windows::Media::Playback;
using namespace Windows::Media::SpeechSynthesis;

namespace {

std::string ToLowerAscii(std::string value) {
  std::transform(value.begin(), value.end(), value.begin(),
                 [](unsigned char c) { return static_cast<char>(std::tolower(c)); });
  return value;
}

template <typename T>
bool TryGetArg(const flutter::EncodableMap& map, const char* key, T& out) {
  auto it = map.find(flutter::EncodableValue(key));
  if (it == map.end()) return false;
  if (std::holds_alternative<T>(it->second)) {
    out = std::get<T>(it->second);
    return true;
  }
  return false;
}

}  // namespace

class WindowsTtsChannel::Impl {
 public:
  explicit Impl(WindowsTtsChannel* owner)
      : owner_(owner),
        synth_(SpeechSynthesizer()),
        player_(MediaPlayer()) {
    synth_.Options().IncludeWordBoundaryMetadata(true);
    SetupPlayerEvents();
  }

  ~Impl() {
    StopInternal(false);
    TeardownPlayerEvents();
    if (player_) {
      player_.Close();
    }
  }

  void Speak(const std::string& text,
             const std::string& voice_name,
             const std::string& locale,
             double volume,
             double rate,
             double pitch) {
    StopInternal(false);

    const uint64_t gen = ++generation_;
    is_speaking_ = true;
    is_paused_ = false;
    active_text_ = text;

    ApplyOptions(voice_name, locale, volume, rate, pitch);
    StartSynthesisAsync(text, gen);
  }

  void Stop() { StopInternal(true); }

  void Pause() {
    if (is_speaking_ && !is_paused_ && player_) {
      player_.Pause();
      is_paused_ = true;
      owner_->EnqueueUiEvent("onPause", flutter::EncodableValue());
    }
  }

  void Resume() {
    if (is_speaking_ && is_paused_ && player_) {
      player_.Play();
      is_paused_ = false;
      owner_->EnqueueUiEvent("onContinue", flutter::EncodableValue());
    }
  }

 private:
  void SetupPlayerEvents() {
    media_ended_token_ = player_.MediaEnded(
        [this](MediaPlayer const&, IInspectable const&) {
          const uint64_t gen = active_playback_gen_.load();
          if (gen != generation_.load() || !is_speaking_.load()) {
            return;
          }
          is_speaking_ = false;
          is_paused_ = false;
          owner_->EnqueueUiEvent("onComplete", flutter::EncodableValue());
        });

    media_failed_token_ = player_.MediaFailed(
        [this](MediaPlayer const&, MediaPlayerFailedEventArgs const& args) {
          const uint64_t gen = active_playback_gen_.load();
          if (gen != generation_.load() || !is_speaking_.load()) {
            return;
          }
          is_speaking_ = false;
          is_paused_ = false;
          const std::string msg = winrt::to_string(args.ErrorMessage());
          owner_->EnqueueUiEvent("onError", flutter::EncodableValue(msg));
        });
  }

  void TeardownPlayerEvents() {
    if (player_) {
      if (media_ended_token_) {
        player_.MediaEnded(media_ended_token_);
        media_ended_token_ = {};
      }
      if (media_failed_token_) {
        player_.MediaFailed(media_failed_token_);
        media_failed_token_ = {};
      }
    }
  }

  void ClearPlaybackItemEvents() {
    for (auto& entry : cue_tokens_) {
      entry.first.CueEntered(entry.second);
    }
    cue_tokens_.clear();
    attached_track_indices_.clear();

    if (active_item_ && tracks_changed_token_) {
      active_item_.TimedMetadataTracksChanged(tracks_changed_token_);
      tracks_changed_token_ = {};
    }
    active_item_ = nullptr;
  }

  void StopInternal(bool emit_cancel) {
    const bool was_speaking = is_speaking_.exchange(false);
    is_paused_ = false;
    ++generation_;

    ClearPlaybackItemEvents();

    if (player_) {
      player_.Pause();
      player_.Source(nullptr);
    }

    if (emit_cancel && was_speaking) {
      owner_->EnqueueUiEvent("onCancel", flutter::EncodableValue());
    }
  }

  void ApplyOptions(const std::string& voice_name,
                    const std::string& locale,
                    double volume,
                    double rate,
                    double pitch) {
    auto options = synth_.Options();
    options.IncludeWordBoundaryMetadata(true);
    options.AudioVolume((std::max)(0.0, (std::min)(1.0, volume)));
    options.SpeakingRate((std::max)(0.5, (std::min)(6.0, rate + 0.5)));
    options.AudioPitch((std::max)(0.0, (std::min)(2.0, pitch)));

    if (!voice_name.empty()) {
      const std::string target_name = ToLowerAscii(voice_name);
      const std::string target_locale = ToLowerAscii(locale);
      auto voices = SpeechSynthesizer::AllVoices();
      VoiceInformation fallback_locale_voice{nullptr};

      for (auto const& voice : voices) {
        const std::string v_name = ToLowerAscii(winrt::to_string(voice.DisplayName()));
        const std::string v_lang = ToLowerAscii(winrt::to_string(voice.Language()));
        if (v_name == target_name &&
            (target_locale.empty() || v_lang == target_locale)) {
          synth_.Voice(voice);
          return;
        }
        if (!fallback_locale_voice && !target_locale.empty() &&
            v_lang == target_locale) {
          fallback_locale_voice = voice;
        }
      }
      if (fallback_locale_voice) {
        synth_.Voice(fallback_locale_voice);
      }
    }
  }

  void AttachSpeechTracks(MediaPlaybackItem const& item,
                          uint64_t gen,
                          const std::string& full_text) {
    if (gen != generation_.load()) return;

    auto tracks = item.TimedMetadataTracks();
    const uint32_t count = tracks.Size();
    for (uint32_t i = 0; i < count; ++i) {
      if (attached_track_indices_.count(i) > 0) {
        continue;
      }
      auto track = tracks.GetAt(i);
      if (track.TimedMetadataKind() == TimedMetadataKind::Speech) {
        attached_track_indices_.insert(i);
        tracks.SetPresentationMode(
            i, TimedMetadataTrackPresentationMode::ApplicationPresented);

        auto token = track.CueEntered(
            [this, gen, full_text](TimedMetadataTrack const&,
                                   MediaCueEventArgs const& args) {
              if (gen != generation_.load() || !is_speaking_.load()) {
                return;
              }
              if (auto speech_cue = args.Cue().try_as<SpeechCue>()) {
                int32_t start = 0;
                int32_t end = 0;
                if (auto start_ref = speech_cue.StartPositionInInput()) {
                  start = start_ref.Value();
                }
                if (auto end_ref = speech_cue.EndPositionInInput()) {
                  end = end_ref.Value();
                }
                const std::string word = winrt::to_string(speech_cue.Text());

                flutter::EncodableMap payload;
                payload[flutter::EncodableValue("text")] =
                    flutter::EncodableValue(full_text);
                payload[flutter::EncodableValue("start")] =
                    flutter::EncodableValue(static_cast<int>(start));
                payload[flutter::EncodableValue("end")] =
                    flutter::EncodableValue(static_cast<int>(end));
                payload[flutter::EncodableValue("word")] =
                    flutter::EncodableValue(word);

                owner_->EnqueueUiEvent("onProgress",
                                       flutter::EncodableValue(payload));
              }
            });
        cue_tokens_.emplace_back(track, token);
      }
    }
  }

  winrt::fire_and_forget StartSynthesisAsync(std::string text, uint64_t gen) {
    try {
      SpeechSynthesisStream stream =
          co_await synth_.SynthesizeTextToStreamAsync(winrt::to_hstring(text));

      if (gen != generation_.load() || !is_speaking_.load()) {
        co_return;
      }

      auto media_source =
          MediaSource::CreateFromStream(stream, stream.ContentType());
      auto playback_item = MediaPlaybackItem(media_source);

      ClearPlaybackItemEvents();
      active_item_ = playback_item;
      active_playback_gen_ = gen;

      tracks_changed_token_ = playback_item.TimedMetadataTracksChanged(
          [this, gen, text](MediaPlaybackItem const& item,
                            IVectorChangedEventArgs const&) {
            AttachSpeechTracks(item, gen, text);
          });

      AttachSpeechTracks(playback_item, gen, text);

      player_.Source(playback_item);
      owner_->EnqueueUiEvent("onStart", flutter::EncodableValue());
      player_.Play();
    } catch (winrt::hresult_error const& err) {
      if (gen == generation_.load() && is_speaking_.exchange(false)) {
        owner_->EnqueueUiEvent(
            "onError",
            flutter::EncodableValue(winrt::to_string(err.message())));
      }
    } catch (...) {
      if (gen == generation_.load() && is_speaking_.exchange(false)) {
        owner_->EnqueueUiEvent(
            "onError",
            flutter::EncodableValue("Unknown Windows TTS synthesis error"));
      }
    }
  }

  WindowsTtsChannel* owner_;
  SpeechSynthesizer synth_;
  MediaPlayer player_;
  MediaPlaybackItem active_item_{nullptr};
  winrt::event_token media_ended_token_{};
  winrt::event_token media_failed_token_{};
  winrt::event_token tracks_changed_token_{};
  std::vector<std::pair<TimedMetadataTrack, winrt::event_token>> cue_tokens_;
  std::unordered_set<uint32_t> attached_track_indices_;

  std::atomic<uint64_t> generation_{0};
  std::atomic<uint64_t> active_playback_gen_{0};
  std::atomic<bool> is_speaking_{false};
  std::atomic<bool> is_paused_{false};
  std::string active_text_;
};

WindowsTtsChannel::WindowsTtsChannel(flutter::BinaryMessenger* messenger,
                                     HWND hwnd)
    : impl_(std::make_unique<Impl>(this)), hwnd_(hwnd) {
  channel_ = std::make_unique<flutter::MethodChannel<flutter::EncodableValue>>(
      messenger, "du_talk/windows_tts",
      &flutter::StandardMethodCodec::GetInstance());

  channel_->SetMethodCallHandler(
      [this](const auto& call, auto result) {
        HandleMethodCall(call, std::move(result));
      });
}

WindowsTtsChannel::~WindowsTtsChannel() = default;

void WindowsTtsChannel::EnqueueUiEvent(const std::string& method,
                                       flutter::EncodableValue args) {
  {
    std::lock_guard<std::mutex> lock(queue_mutex_);
    event_queue_.push(PendingEvent{method, std::move(args)});
  }
  if (hwnd_ != nullptr) {
    PostMessage(hwnd_, kWindowsTtsEventMessage, 0, 0);
  }
}

void WindowsTtsChannel::ProcessPendingEvents() {
  std::queue<PendingEvent> local_queue;
  {
    std::lock_guard<std::mutex> lock(queue_mutex_);
    std::swap(local_queue, event_queue_);
  }

  while (!local_queue.empty()) {
    PendingEvent ev = std::move(local_queue.front());
    local_queue.pop();
    if (ev.args.IsNull()) {
      channel_->InvokeMethod(ev.method, nullptr);
    } else {
      channel_->InvokeMethod(
          ev.method,
          std::make_unique<flutter::EncodableValue>(std::move(ev.args)));
    }
  }
}

void WindowsTtsChannel::HandleMethodCall(
    const flutter::MethodCall<flutter::EncodableValue>& call,
    std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>> result) {
  const std::string& method = call.method_name();

  if (method == "speak") {
    const auto* args = std::get_if<flutter::EncodableMap>(call.arguments());
    if (!args) {
      result->Error("INVALID_ARGS", "Expected map arguments for speak");
      return;
    }

    std::string text;
    if (!TryGetArg(*args, "text", text) || text.empty()) {
      result->Success(flutter::EncodableValue(0));
      return;
    }

    std::string voice_name;
    std::string locale;
    double volume = 0.8;
    double rate = 0.5;
    double pitch = 1.0;

    TryGetArg(*args, "voiceName", voice_name);
    TryGetArg(*args, "locale", locale);
    TryGetArg(*args, "volume", volume);
    TryGetArg(*args, "rate", rate);
    TryGetArg(*args, "pitch", pitch);

    impl_->Speak(text, voice_name, locale, volume, rate, pitch);
    result->Success(flutter::EncodableValue(1));
    return;
  }

  if (method == "stop") {
    impl_->Stop();
    result->Success(flutter::EncodableValue(1));
    return;
  }

  if (method == "pause") {
    impl_->Pause();
    result->Success(flutter::EncodableValue(1));
    return;
  }

  if (method == "resume") {
    impl_->Resume();
    result->Success(flutter::EncodableValue(1));
    return;
  }

  result->NotImplemented();
}
