import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

/// The ring: a sound that behaves like a call, with the request full screen. Never a real call.
/// - iPhone: the ring push plays ring.caf (copied where iOS looks for notification sounds);
///   the request screen loops it while it's showing.
/// - Android: a full-screen ringing notification when the person allowed it, else a loud one.
/// Only the app's own code calls this, for rings the Assentry service started.
class Ringer {
  Ringer._();
  static const _channel = MethodChannel('io.assentry.app/ring');
  static String? _path;
  static Timer? _limit;

  /// iPhone plays custom notification sounds only from Library/Sounds or the app bundle.
  static Future<void> install() async {
    if (!Platform.isIOS) return;
    try {
      final dir = Directory('${(await getLibraryDirectory()).path}/Sounds');
      await dir.create(recursive: true);
      final file = File('${dir.path}/ring.caf');
      final bytes = await rootBundle.load('assets/sounds/ring.caf');
      if (!await file.exists() || await file.length() != bytes.lengthInBytes) {
        await file.writeAsBytes(bytes.buffer.asUint8List(), flush: true);
      }
      _path = file.path;
    } catch (e) {
      debugPrint('[ring] could not install the sound: $e');
    }
  }

  /// Loops the ring for at most 30 seconds, like an unanswered call.
  static Future<void> start() async {
    if (Platform.isIOS && _path == null) await install();
    _limit?.cancel();
    _limit = Timer(const Duration(seconds: 30), stop);
    await _channel
        .invokeMethod('start', {'path': ?_path})
        .catchError((_) => null);
  }

  static Future<void> stop() async {
    _limit?.cancel();
    _limit = null;
    await _channel.invokeMethod('stop').catchError((_) => null);
  }

  /// Android, app in the background: the full-screen ringing request.
  static Future<void> showAndroid(Map<String, String> ring) =>
      _channel.invokeMethod('show', ring).catchError((_) => null);

  static Future<void> cancelAndroid() =>
      _channel.invokeMethod('cancel').catchError((_) => null);

  /// Android 14 and later: full-screen notifications need the person's say-so once.
  static Future<bool> canFullScreen() async {
    if (!Platform.isAndroid) return true;
    return await _channel
            .invokeMethod<bool>('canFullScreen')
            .catchError((_) => true) ??
        true;
  }

  static Future<void> openFullScreenSettings() =>
      _channel.invokeMethod('openFullScreenSettings').catchError((_) => null);

  static Future<void> askAndroidNotifications() =>
      _channel.invokeMethod('askNotifications').catchError((_) => null);

  /// A ring opened from the Android notification before the app was running.
  static Future<Map<String, dynamic>?> initialAndroidRing() async {
    if (!Platform.isAndroid) return null;
    final m = await _channel
        .invokeMethod<Map>('initialRing')
        .catchError((_) => null);
    return m == null ? null : Map<String, dynamic>.from(m);
  }

  static void listen(void Function(Map<String, dynamic> ring) onTap) {
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'ringTap') {
        onTap(Map<String, dynamic>.from(call.arguments as Map));
      }
    });
  }
}
