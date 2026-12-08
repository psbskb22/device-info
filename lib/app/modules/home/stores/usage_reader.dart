/// `readUsageSample()` and `processorCount` for this platform.
library;

export 'usage_reader_native.dart'
    if (dart.library.js_interop) 'usage_reader_web.dart';
