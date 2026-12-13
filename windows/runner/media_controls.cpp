#include "media_controls.h"

#include <flutter/standard_method_codec.h>
#include <roapi.h>
#include <systemmediatransportcontrolsinterop.h>
#include <wrl/event.h>
#include <wrl/wrappers/corewrappers.h>

#include <string>

using ABI::Windows::Foundation::ITypedEventHandler;
using ABI::Windows::Media::IMusicDisplayProperties;
using ABI::Windows::Media::ISystemMediaTransportControls;
using ABI::Windows::Media::ISystemMediaTransportControlsButtonPressedEventArgs;
using ABI::Windows::Media::SystemMediaTransportControls;
using ABI::Windows::Media::SystemMediaTransportControlsButton;
using ABI::Windows::Media::SystemMediaTransportControlsButtonPressedEventArgs;
using Microsoft::WRL::Callback;
using Microsoft::WRL::ComPtr;
using Microsoft::WRL::Wrappers::HStringReference;

namespace {

// Höchstlänge für Titel und Interpret (Dart kürzt schon; hier nochmals).
constexpr size_t kMaxText = 300;

std::wstring Utf8ToWide(const std::string& s) {
  std::string in = s.size() > kMaxText * 4 ? s.substr(0, kMaxText * 4) : s;
  if (in.empty()) return std::wstring();
  int n = ::MultiByteToWideChar(CP_UTF8, 0, in.data(), static_cast<int>(in.size()), nullptr, 0);
  if (n <= 0) return std::wstring();
  std::wstring out(static_cast<size_t>(n), L'\0');
  ::MultiByteToWideChar(CP_UTF8, 0, in.data(), static_cast<int>(in.size()), out.data(), n);
  if (out.size() > kMaxText) out.resize(kMaxText);
  // Steuerzeichen entfernen.
  std::wstring clean;
  clean.reserve(out.size());
  for (wchar_t c : out) {
    if (c >= 0x20 && c != 0x7f) clean.push_back(c);
  }
  return clean;
}

const flutter::EncodableValue* Find(const flutter::EncodableMap& m, const char* key) {
  auto it = m.find(flutter::EncodableValue(std::string(key)));
  return it == m.end() ? nullptr : &it->second;
}

std::string GetString(const flutter::EncodableMap& m, const char* key) {
  const auto* v = Find(m, key);
  const auto* s = v ? std::get_if<std::string>(v) : nullptr;
  return s ? *s : std::string();
}

bool GetBool(const flutter::EncodableMap& m, const char* key) {
  const auto* v = Find(m, key);
  const auto* b = v ? std::get_if<bool>(v) : nullptr;
  return b && *b;
}

}  // namespace

MediaControls::MediaControls(flutter::BinaryMessenger* messenger, HWND window) {
  channel_ = std::make_unique<flutter::MethodChannel<flutter::EncodableValue>>(
      messenger, "auralis/media", &flutter::StandardMethodCodec::GetInstance());
  channel_->SetMethodCallHandler([this](const auto& call, auto result) { HandleCall(call, std::move(result)); });

  ComPtr<ISystemMediaTransportControlsInterop> interop;
  HRESULT hr = ::RoGetActivationFactory(
      HStringReference(RuntimeClass_Windows_Media_SystemMediaTransportControls).Get(), IID_PPV_ARGS(&interop));
  if (FAILED(hr) || !interop) return;
  hr = interop->GetForWindow(window, IID_PPV_ARGS(&smtc_));
  if (FAILED(hr) || !smtc_) {
    smtc_.Reset();
    return;
  }
  smtc_->get_DisplayUpdater(&display_);

  // Tasten kommen in einem Hintergrund-Thread; nur die Nummer der Taste wird
  // an das Fenster geschickt, ausgewertet wird im Haupt-Thread.
  auto handler = Callback<ITypedEventHandler<SystemMediaTransportControls*, SystemMediaTransportControlsButtonPressedEventArgs*>>(
      [window](ISystemMediaTransportControls*, ISystemMediaTransportControlsButtonPressedEventArgs* args) -> HRESULT {
        SystemMediaTransportControlsButton button;
        if (args && SUCCEEDED(args->get_Button(&button))) {
          ::PostMessage(window, kMediaButtonMessage, static_cast<WPARAM>(button), 0);
        }
        return S_OK;
      });
  if (SUCCEEDED(smtc_->add_ButtonPressed(handler.Get(), &token_))) registered_ = true;
  smtc_->put_IsEnabled(false);
}

MediaControls::~MediaControls() {
  if (channel_) channel_->SetMethodCallHandler(nullptr);
  if (smtc_) {
    if (registered_) smtc_->remove_ButtonPressed(token_);
    smtc_->put_IsEnabled(false);
  }
}

void MediaControls::OnButton(WPARAM button) {
  const char* name = nullptr;
  switch (static_cast<SystemMediaTransportControlsButton>(button)) {
    case ABI::Windows::Media::SystemMediaTransportControlsButton_Play:
      name = "play";
      break;
    case ABI::Windows::Media::SystemMediaTransportControlsButton_Pause:
      name = "pause";
      break;
    case ABI::Windows::Media::SystemMediaTransportControlsButton_Stop:
      name = "stop";
      break;
    case ABI::Windows::Media::SystemMediaTransportControlsButton_Next:
      name = "next";
      break;
    case ABI::Windows::Media::SystemMediaTransportControlsButton_Previous:
      name = "previous";
      break;
    default:
      return;
  }
  if (channel_) {
    channel_->InvokeMethod("button", std::make_unique<flutter::EncodableValue>(std::string(name)));
  }
}

void MediaControls::HandleCall(const flutter::MethodCall<flutter::EncodableValue>& call,
                               std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>> result) {
  if (call.method_name() == "update") {
    const auto* args = std::get_if<flutter::EncodableMap>(call.arguments());
    if (!args) {
      result->Error("bad_args");
      return;
    }
    result->Success(flutter::EncodableValue(Update(*args)));
  } else if (call.method_name() == "clear") {
    Clear();
    result->Success();
  } else {
    result->NotImplemented();
  }
}

bool MediaControls::Update(const flutter::EncodableMap& args) {
  if (!smtc_ || !display_) return false;
  const bool playing = GetBool(args, "playing");
  smtc_->put_IsEnabled(true);
  smtc_->put_IsPlayEnabled(true);
  smtc_->put_IsPauseEnabled(true);
  smtc_->put_IsStopEnabled(true);
  smtc_->put_IsNextEnabled(GetBool(args, "canNext"));
  smtc_->put_IsPreviousEnabled(GetBool(args, "canPrevious"));
  smtc_->put_PlaybackStatus(playing ? ABI::Windows::Media::MediaPlaybackStatus_Playing
                                    : ABI::Windows::Media::MediaPlaybackStatus_Paused);

  display_->put_Type(ABI::Windows::Media::MediaPlaybackType_Music);
  ComPtr<IMusicDisplayProperties> music;
  if (SUCCEEDED(display_->get_MusicProperties(&music)) && music) {
    const std::wstring title = Utf8ToWide(GetString(args, "title"));
    const std::wstring artist = Utf8ToWide(GetString(args, "artist"));
    music->put_Title(HStringReference(title.c_str(), static_cast<unsigned int>(title.size())).Get());
    music->put_Artist(HStringReference(artist.c_str(), static_cast<unsigned int>(artist.size())).Get());
  }
  return SUCCEEDED(display_->Update());
}

void MediaControls::Clear() {
  if (!smtc_) return;
  if (display_) {
    display_->ClearAll();
    display_->Update();
  }
  smtc_->put_PlaybackStatus(ABI::Windows::Media::MediaPlaybackStatus_Closed);
  smtc_->put_IsEnabled(false);
}
