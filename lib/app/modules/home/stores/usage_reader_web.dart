import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'usage.dart';

@JS('navigator')
external JSObject get _navigator;

/// How many cores the browser says the device has.
int? get processorCount =>
    (_navigator['hardwareConcurrency'] as JSNumber?)?.toDartInt;

/// Browsers keep the device's load, memory and disks from pages, so the
/// sample is empty.
Future<UsageSample?> readUsageSample() async => const UsageSample();
