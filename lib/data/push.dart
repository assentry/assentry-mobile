import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_callkit_incoming/entities/entities.dart';
import 'package:flutter_callkit_incoming/flutter_callkit_incoming.dart';
import 'package:flutter_timezone/flutter_timezone.dart';

import '../screens/call/request_screen.dart';
import 'api.dart';
import 'auth.dart';
import 'models.dart';
import 'settings.dart';

/// How Assentry reaches this phone when an agent is waiting on the person.
///
/// Only the Assentry service decides to notify or ring, from the person's own rules
/// (Settings, Reaching you). This file only tells the service where this phone is, and
/// opens the right screen when a notification or ring is answered. Nothing here, and
/// nothing anywhere in the app, can start a ring.
class Push extends ChangeNotifier {
  Push._();
  static final instance = Push._();

  /// The native side on iPhone: the notification permission, the push address, and taps.
  static const _channel = MethodChannel('io.assentry.app/push');

  /// Builds for TestFlight and the App Store pass --dart-define=APNS_PRODUCTION=true.
  static const _apnsProduction = bool.fromEnvironment('APNS_PRODUCTION');

  /// "authorized", "denied", "notDetermined", "provisional" or "unsupported".
  String status = 'notDetermined';
  String? _pushToken;
  String? _voipToken;
  bool _started = false;

  bool get allowed => status == 'authorized' || status == 'provisional';

  /// Notifications reach this phone: the phone allows them and the person hasn't switched them off.
  bool get on => allowed && Settings.instance.notifications;

  /// The Notifications switch. On asks the phone (or opens its settings if it said no before);
  /// off tells the service to stop sending notifications here.
  Future<void> setOn(bool value) async {
    await Settings.instance.setNotifications(value);
    if (value && !allowed) {
      if (status == 'denied') {
        await openSettings();
        return;
      }
      if (await requestPermission()) {
        await _channel.invokeMethod('register').catchError((_) => null);
      }
    }
    await register();
    notifyListeners();
  }

  Future<void> start() async {
    if (_started) return;
    _started = true;
    if (Platform.isIOS) {
      _channel.setMethodCallHandler(_fromNative);
      FlutterCallkitIncoming.onEvent.listen(_onCallEvent);
    }
    await refreshStatus();
    if (allowed) {
      await _channel.invokeMethod('register').catchError((_) => null);
    }
    await _readVoip();
    await register();
    // A notification or call that opened the app.
    if (Platform.isIOS) {
      final tap = await _channel
          .invokeMethod<Map>('initialTap')
          .catchError((_) => null);
      if (tap != null) _openFromPayload(Map<String, dynamic>.from(tap));
      await _answeredWhileStarting();
    }
  }

  Future<void> refreshStatus() async {
    if (!Platform.isIOS) {
      // Android: the app alerts while it's open; reaching a closed Android app needs Firebase.
      status = 'unsupported';
      notifyListeners();
      return;
    }
    status =
        await _channel
            .invokeMethod<String>('status')
            .catchError((_) => 'notDetermined') ??
        'notDetermined';
    notifyListeners();
  }

  /// Asks the phone for permission to notify. Returns whether it was given.
  Future<bool> requestPermission() async {
    if (!Platform.isIOS) return false;
    final ok =
        await _channel
            .invokeMethod<bool>('permission')
            .catchError((_) => false) ??
        false;
    await refreshStatus();
    return ok;
  }

  Future<void> openSettings() =>
      _channel.invokeMethod('openSettings').catchError((_) => null);

  Future<void> _readVoip() async {
    if (!Platform.isIOS) return;
    final t = await FlutterCallkitIncoming.getDevicePushTokenVoIP().catchError(
      (_) => null,
    );
    if (t != null && t.isNotEmpty) _voipToken = t;
  }

  Future<String?> _timeZone() async {
    try {
      return (await FlutterTimezone.getLocalTimezone()).identifier;
    } catch (_) {
      return null;
    }
  }

  /// Tells the service where to reach this phone, and its time zone (for quiet hours).
  Future<void> register() async {
    if (!Auth.instance.signedIn) return;
    try {
      await Api.instance.put('/me/device', {
        'platform': Platform.isIOS ? 'ios' : 'android',
        'pushToken': on ? _pushToken : null,
        'voipToken': _voipToken,
        if (Platform.isIOS)
          'apnsEnv': _apnsProduction ? 'production' : 'sandbox',
        'timeZone': ?await _timeZone(),
      });
    } on ApiError catch (e) {
      debugPrint('[push] register failed: ${e.message}');
    }
  }

  Future<dynamic> _fromNative(MethodCall call) async {
    switch (call.method) {
      case 'token':
        _pushToken = call.arguments as String?;
        await register();
      case 'tap':
        _openFromPayload(Map<String, dynamic>.from(call.arguments as Map));
    }
  }

  /// A notification was opened: show what it's about.
  void _openFromPayload(Map<String, dynamic> p) {
    final a = p['assentry'] is Map
        ? Map<String, dynamic>.from(p['assentry'] as Map)
        : p;
    final kind = a['kind'] as String?;
    final itemId = a['itemId'] as String?;
    if (kind == null || itemId == null || !Auth.instance.signedIn) return;
    // Let the first frame settle when the tap launched the app.
    Future.delayed(
      const Duration(milliseconds: 400),
      () => RequestScreen.show(kind: kind, itemId: itemId),
    );
  }

  // ---- Rings (iPhone: CallKit) ----

  Future<void> _onCallEvent(CallEvent? e) async {
    switch (e) {
      case CallEventActionDidUpdateDevicePushTokenVoip():
        await _readVoip();
        await register();
      case CallEventActionCallAccept(:final callKitParams):
        // Answering never decides anything: it opens the request, and the person chooses there.
        await FlutterCallkitIncoming.endAllCalls();
        _showRing(callKitParams.extra);
      case CallEventActionCallDecline(:final callKitParams):
        // Declining the call only stops the ringing; the request still waits in the app.
        final id = callKitParams.extra?['id'];
        if (id is String) {
          await Api.instance
              .post('/me/rings/$id/answered')
              .catchError((_) => <String, dynamic>{});
        }
      default:
        break;
    }
  }

  Future<void> _answeredWhileStarting() async {
    final calls = await FlutterCallkitIncoming.activeCalls().catchError(
      (_) => <CallKitParams>[],
    );
    final accepted = calls.where((c) => c.isAccepted).firstOrNull;
    if (accepted == null) return;
    await FlutterCallkitIncoming.endAllCalls();
    _showRing(accepted.extra);
  }

  void _showRing(Map<String, dynamic>? extra) {
    final kind = extra?['kind'];
    final itemId = extra?['itemId'];
    if (kind is! String || itemId is! String || !Auth.instance.signedIn) return;
    Future.delayed(const Duration(milliseconds: 400), () {
      RequestScreen.show(
        kind: kind,
        itemId: itemId,
        ringId: extra?['id'] as String?,
        title: extra?['title'] as String?,
        body: extra?['body'] as String?,
        agentName: extra?['agentName'] as String?,
      );
    });
  }

  /// Rings the service started, found while the app is open (no push keys needed for this).
  void onRings(List<Ring> rings) {
    final shown = Settings.instance.shownRings;
    final next = rings.where((r) => !shown.contains(r.id)).firstOrNull;
    if (next == null) return;
    Settings.instance.markRingShown(next.id);
    RequestScreen.show(
      kind: next.kind,
      itemId: next.itemId,
      ringId: next.id,
      title: next.title,
      body: next.body,
      agentName: next.agentName,
    );
  }
}
