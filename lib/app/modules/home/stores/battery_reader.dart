/// `readDeviceBattery()`: the app's own battery reader for this platform.
library;

export 'battery_reader_native.dart'
    if (dart.library.js_interop) 'battery_reader_web.dart';
