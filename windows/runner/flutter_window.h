#ifndef RUNNER_FLUTTER_WINDOW_H_
#define RUNNER_FLUTTER_WINDOW_H_

#include <flutter/dart_project.h>
#include <flutter/encodable_value.h>
#include <flutter/flutter_view_controller.h>
#include <flutter/method_channel.h>

#include <memory>

#include "usage_reader.h"
#include "win32_window.h"

// A window that does nothing but host a Flutter view.
class FlutterWindow : public Win32Window {
 public:
  // Creates a new FlutterWindow hosting a Flutter view running |project|.
  explicit FlutterWindow(const flutter::DartProject& project);
  virtual ~FlutterWindow();

 protected:
  // Win32Window:
  bool OnCreate() override;
  void OnDestroy() override;
  LRESULT MessageHandler(HWND window, UINT const message, WPARAM const wparam,
                         LPARAM const lparam) noexcept override;

 private:
  // The project to run.
  flutter::DartProject project_;

  // The Flutter instance hosted by this window.
  std::unique_ptr<flutter::FlutterViewController> flutter_controller_;

  // Answers getBatteryInfo for lib/app/modules/home/stores/
  // battery_reader_native.dart.
  std::unique_ptr<flutter::MethodChannel<flutter::EncodableValue>>
      battery_channel_;

  // Answers getConnection for lib/app/modules/home/stores/
  // connection_reader_native.dart.
  std::unique_ptr<flutter::MethodChannel<flutter::EncodableValue>>
      connection_channel_;

  // Answers getUsage for lib/app/modules/home/stores/
  // usage_reader_native.dart.
  std::unique_ptr<flutter::MethodChannel<flutter::EncodableValue>>
      usage_channel_;
  // Shared with the threads that do the reading.
  std::shared_ptr<UsageReader> usage_reader_;
};

#endif  // RUNNER_FLUTTER_WINDOW_H_
