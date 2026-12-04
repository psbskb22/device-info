#include "flutter_window.h"

#include <flutter/standard_method_codec.h>

#include <optional>

#include "connection_reader.h"
#include "flutter/generated_plugin_registrant.h"

namespace {

// Windows reports the charge level and whether it is charging. Health,
// voltage and remaining charge need the battery driver's IOCTLs, so they stay
// null. Returns nothing on PCs without a battery.
std::optional<flutter::EncodableMap> ReadBatteryInfo() {
  constexpr BYTE kCharging = 8;
  constexpr BYTE kNoSystemBattery = 128;
  constexpr BYTE kUnknownStatus = 255;
  constexpr BYTE kOffline = 0;  // ACLineStatus: running on the battery.

  SYSTEM_POWER_STATUS status;
  if (!GetSystemPowerStatus(&status) || status.BatteryFlag == kUnknownStatus ||
      (status.BatteryFlag & kNoSystemBattery) != 0 ||
      status.BatteryLifePercent > 100) {
    return std::nullopt;
  }
  flutter::EncodableMap info{
      {flutter::EncodableValue("level"),
       flutter::EncodableValue(static_cast<int32_t>(status.BatteryLifePercent))},
  };
  // Left out when on AC power but not charging, such as when full.
  if ((status.BatteryFlag & kCharging) != 0) {
    info[flutter::EncodableValue("isCharging")] = flutter::EncodableValue(true);
  } else if (status.ACLineStatus == kOffline) {
    info[flutter::EncodableValue("isCharging")] = flutter::EncodableValue(false);
  }
  return info;
}

}  // namespace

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

  battery_channel_ =
      std::make_unique<flutter::MethodChannel<flutter::EncodableValue>>(
          flutter_controller_->engine()->messenger(),
          "com.psbskb.deviceinfo/battery",
          &flutter::StandardMethodCodec::GetInstance());
  battery_channel_->SetMethodCallHandler(
      [](const flutter::MethodCall<flutter::EncodableValue>& call,
         std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>>
             result) {
        if (call.method_name() != "getBatteryInfo") {
          result->NotImplemented();
          return;
        }
        std::optional<flutter::EncodableMap> info = ReadBatteryInfo();
        if (info) {
          result->Success(flutter::EncodableValue(*info));
        } else {
          result->Success();
        }
      });

  connection_channel_ =
      std::make_unique<flutter::MethodChannel<flutter::EncodableValue>>(
          flutter_controller_->engine()->messenger(),
          "com.psbskb.deviceinfo/connection",
          &flutter::StandardMethodCodec::GetInstance());
  connection_channel_->SetMethodCallHandler(
      [](const flutter::MethodCall<flutter::EncodableValue>& call,
         std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>>
             result) {
        if (call.method_name() != "getConnection") {
          result->NotImplemented();
          return;
        }
        flutter::EncodableList types;
        for (const std::string& type : ReadConnection()) {
          types.emplace_back(type);
        }
        result->Success(flutter::EncodableValue(types));
      });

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

void FlutterWindow::OnDestroy() {
  battery_channel_ = nullptr;
  connection_channel_ = nullptr;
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
