import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

import 'settings.dart';

/// The ring: a sound that behaves like a call, with the request full screen. Never a real call.
/// - iPhone: the ring push plays ring.caf (copied where iOS looks for notification sounds);
///   the request screen loops it while it's showing.
/// - Android: a full-screen ringing notification when the person allowed it, else a loud one.
/// Only the app's own code calls this, for rings the Assentry service started.
/// The tones a person can choose from. Each is a file in the app, and the
/// service names the chosen one when it rings.
const ringTones = {
  'chime': 'Chime',
  'bell': 'Bell',
  'pulse': 'Pulse',
  'marimba': 'Marimba',
  'alert': 'Alert',
};

/// Chime keeps the name every build has, so an older app still rings.
String ringToneFile(String tone) =>
    tone == 'chime' || !ringTones.containsKey(tone)
    ? 'ring.caf'
    : 'tone_$tone.caf';

class Ringer {
  Ringer._();
  static const _channel = MethodChannel('io.assentry.app/ring');
  static String? _folder;
  static Timer? _limit;

  /// iPhone plays custom notification sounds only from Library/Sounds or the app bundle.
  static Future<void> install() async {
    if (!Platform.isIOS) return;
    try {
      final dir = Directory('${(await getLibraryDirectory()).path}/Sounds');
      await dir.create(recursive: true);
      for (final tone in ringTones.keys) {
        final name = ringToneFile(tone);
        final file = File('${dir.path}/$name');
        final bytes = await rootBundle.load('assets/sounds/$name');
        if (!await file.exists() ||
            await file.length() != bytes.lengthInBytes) {
          await file.writeAsBytes(bytes.buffer.asUint8List(), flush: true);
        }
      }
      _folder = dir.path;
    } catch (e) {
      debugPrint('[ring] could not install the sounds: $e');
    }
  }

  /// Loops the chosen tone, with vibration, for at most 30 seconds, like an
  /// unanswered call.
  static Future<void> start() =>
      _play(Settings.instance.ringTone, const Duration(seconds: 30), true);

  /// A few seconds of a tone, for choosing one.
  static Future<void> preview(String tone) async {
    await stop();
    await _play(tone, const Duration(seconds: 3), false);
  }

  static Future<void> _play(String tone, Duration length, bool buzz) async {
    if (Platform.isIOS && _folder == null) await install();
    _limit?.cancel();
    _limit = Timer(length, stop);
    final path = _folder == null ? null : '$_folder/${ringToneFile(tone)}';
    await _channel
        .invokeMethod('start', {'path': ?path, 'vibrate': buzz})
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
