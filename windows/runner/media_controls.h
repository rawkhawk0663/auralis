#ifndef RUNNER_MEDIA_CONTROLS_H_
#define RUNNER_MEDIA_CONTROLS_H_

#include <flutter/binary_messenger.h>
#include <flutter/encodable_value.h>
#include <flutter/method_channel.h>
#include <windows.h>
#include <windows.media.h>
#include <wrl/client.h>

#include <memory>

// Fenster-Nachricht, mit der eine Medientaste (aus einem Hintergrund-Thread
// von Windows) an das Hauptfenster weitergereicht wird.
constexpr UINT kMediaButtonMessage = WM_APP + 0x51;

// Anbindung an die Windows-Mediensteuerung (Medientasten der Tastatur,
// Anzeige bei der Lautstärke, Sperrbildschirm). Kanal "auralis/media":
//   Dart -> Windows: "update" {title, artist, playing, canPrevious, canNext}, "clear"
//   Windows -> Dart: "button" mit "play" | "pause" | "next" | "previous" | "stop"
// Bilder werden bewusst nicht übergeben (Windows würde sie selbst und ohne
// Zertifikats-Pinning aus dem Netz laden).
class MediaControls {
 public:
  MediaControls(flutter::BinaryMessenger* messenger, HWND window);
  ~MediaControls();

  // Im Haupt-Thread aufrufen (aus dem Fenster-Nachrichten-Handler).
  void OnButton(WPARAM button);

 private:
  void HandleCall(const flutter::MethodCall<flutter::EncodableValue>& call,
                  std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>> result);
  bool Update(const flutter::EncodableMap& args);
  void Clear();

  std::unique_ptr<flutter::MethodChannel<flutter::EncodableValue>> channel_;
  Microsoft::WRL::ComPtr<ABI::Windows::Media::ISystemMediaTransportControls> smtc_;
  Microsoft::WRL::ComPtr<ABI::Windows::Media::ISystemMediaTransportControlsDisplayUpdater> display_;
  EventRegistrationToken token_{};
  bool registered_ = false;
};

#endif  // RUNNER_MEDIA_CONTROLS_H_
