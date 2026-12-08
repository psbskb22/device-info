#ifndef RUNNER_USAGE_READER_H_
#define RUNNER_USAGE_READER_H_

#include <flutter/encodable_value.h>

#include <mutex>
#include <optional>

// Reads CPU, GPU, memory, disk and process usage for the usage tab, as the
// map lib/app/modules/home/stores/usage.dart describes.
class UsageReader {
 public:
  UsageReader();
  ~UsageReader();

  UsageReader(const UsageReader&) = delete;
  UsageReader& operator=(const UsageReader&) = delete;

  // Takes tens of milliseconds, so call it off the UI thread. Safe to call
  // from any thread.
  flutter::EncodableMap Read();

 private:
  // The busiest GPU engine's load, 0-100. Nothing where Windows has no GPU
  // counters, as in some virtual machines.
  std::optional<double> ReadGpuPercent();

  // The performance counter query behind ReadGpuPercent (PDH handles). It
  // stays open because a load is the change between two collections.
  void* gpu_query_ = nullptr;
  void* gpu_counter_ = nullptr;

  // The processor's model and rated speed, read once.
  flutter::EncodableMap cpu_description_;

  // One read at a time: the query is not made for sharing.
  std::mutex mutex_;
};

#endif  // RUNNER_USAGE_READER_H_
