// The app's own native code answers on a method channel; browsers use
// navigator.onLine and the Network Information API instead.
export 'connection_reader_native.dart'
    if (dart.library.js_interop) 'connection_reader_web.dart';
