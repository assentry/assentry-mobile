import 'dart:io';

import 'package:flutter/services.dart';

import 'models.dart';
import 'store.dart';

/// The wording for what's waiting, shared by the Overview card and the phone's status area.
String sitesWaitingLine(int n) =>
    n == 1 ? '1 site is waiting for you' : '$n sites are waiting for you';
String permissionsWaitingLine(int n) =>
    n == 1 ? '1 agent needs your permission' : '$n agents need your permission';
String detailsWaitingLine(int n) =>
    n == 1 ? '1 detail needs your attention' : '$n details need your attention';

/// What's waiting, kept up in the phone's status area while there is something:
/// the Dynamic Island and lock screen on iPhone (a Live Activity), a Live Update
/// chip in the status bar on Android 16 (a pinned notification on older Android).
/// It follows the app's own data, so it never shows more than the Overview does,
/// and goes away as soon as nothing is waiting or the person signs out.
class LiveStatus {
  LiveStatus._();
  static const _channel = MethodChannel('io.assentry.app/live');
  static String? _shown;

  /// Starts following the app's data. [onOpen] gets "activity" or "profile" when the person taps it.
  static Future<void> start(void Function(String place) onOpen) async {
    if (!Platform.isIOS && !Platform.isAndroid) return;
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'open') onOpen('${call.arguments}');
    });
    Store.instance.removeListener(_sync);
    Store.instance.addListener(_sync);
    _sync();
    try {
      final first = await _channel.invokeMethod<String>('initialOpen');
      if (first != null) onOpen(first);
    } catch (_) {}
  }

  /// Signed out: nothing about the account stays on screen.
  static Future<void> stop() async {
    Store.instance.removeListener(_sync);
    _shown = null;
    try {
      await _channel.invokeMethod('end');
    } catch (_) {}
  }

  static void _sync() => show(Store.instance.notices);

  static Future<void> show(Notices n) async {
    final asks = n.permissions.length;
    final lines = [
      if (asks > 0) permissionsWaitingLine(asks),
      if (n.sites > 0) sitesWaitingLine(n.sites),
      if (n.count > 0) detailsWaitingLine(n.count),
    ];
    final key = lines.join('|');
    if (key == _shown) return;
    _shown = key;
    try {
      if (lines.isEmpty) {
        await _channel.invokeMethod('end');
      } else {
        await _channel.invokeMethod('update', {
          'total': asks + n.sites + n.count,
          'lines': lines,
          // Where it's answered: a permission ask on the home page's Needs you.
          'opens': asks > 0
              ? 'overview'
              : (n.sites > 0 ? 'activity' : 'profile'),
        });
      }
    } catch (_) {
      _shown = null;
    }
  }
}
