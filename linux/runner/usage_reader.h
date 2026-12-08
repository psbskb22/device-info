#ifndef RUNNER_USAGE_READER_H_
#define RUNNER_USAGE_READER_H_

#include <flutter_linux/flutter_linux.h>

// CPU, GPU, memory, disk and process usage for the usage tab, as the map
// lib/app/modules/home/stores/usage.dart describes. Reads /proc and /sys, a
// file or more per process, so call it off the main thread. The caller owns
// the result.
FlValue* read_usage();

#endif  // RUNNER_USAGE_READER_H_
