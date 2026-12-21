import 'package:flutter/services.dart';

import '../data/settings.dart';

/// Vibration on taps, switched off in Settings for those who do not want it.
abstract final class Haptics {
  /// Tab changes, switches, picks.
  static void select() {
    if (Settings.instance.haptics) HapticFeedback.selectionClick();
  }

  /// Approve, Allow, Delete.
  static void press() {
    if (Settings.instance.haptics) HapticFeedback.mediumImpact();
  }
}
