import 'package:flutter/foundation.dart';

/// Which resource the performance tab shows, and the way to ask for it from
/// elsewhere: tapping a usage meter calls [open], the tab bar then switches
/// to the performance tab, and the tab shows [resource].
class PerformanceFocus extends ChangeNotifier {
  static const cpu = 'cpu';
  static const memory = 'memory';
  static const gpu = 'gpu';

  /// One of [cpu], [memory] and [gpu].
  String get resource => _resource;
  String _resource = cpu;

  /// Shows [resource] without leaving the tab that is open: for the
  /// performance tab's own selector.
  void select(String resource) {
    if (resource == _resource) return;
    _resource = resource;
    notifyListeners();
  }

  /// How many times [open] has been called, so listeners can tell an [open]
  /// from a [select].
  int get openCount => _openCount;
  int _openCount = 0;

  /// Shows [resource] and brings the performance tab forward. Notifies even
  /// when the resource is already picked, because the tab may not be open.
  void open(String resource) {
    _resource = resource;
    _openCount++;
    notifyListeners();
  }
}
