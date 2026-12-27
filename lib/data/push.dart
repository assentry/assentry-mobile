import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' show AppLifecycleState, WidgetsBinding;
import 'package:flutter_timezone/flutter_timezone.dart';

import '../screens/call/request_screen.dart';
import '../ui/nav.dart';
import 'api.dart';
import 'auth.dart';
import 'store.dart';
import 'models.dart';
import 'ring.dart';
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

  /// The call side on iPhone: the VoIP address, and what the person did with a
  /// ring that came as a call. See ios/Runner/CallRing.swift.
  static const _callChannel = MethodChannel('io.assentry.app/call');

  /// Builds for TestFlight and the App Store pass --dart-define=APNS_PRODUCTION=true.
  static const _apnsProduction = bool.fromEnvironment('APNS_PRODUCTION');

  /// "authorized", "denied", "notDetermined", "provisional" or "unsupported".
  String status = 'notDetermined';
  String? _pushToken;

  /// Whether iPhone has said yet if it allows notifications. Until it has,
  /// [status] is only a guess.
  bool _statusKnown = false;

  /// Where a ring is sent so it can take over a locked phone. A notification
  /// cannot do that; a call can. Null until iPhone gives it, and on Android.
  String? _voipToken;
  bool _started = false;

  bool get allowed => status == 'authorized' || status == 'provisional';

  /// Notifications reach this phone: the phone allows them and the person hasn't switched them off.
  bool get on => allowed && Settings.instance.notifications;

  /// Nothing can reach this phone: the person wants to be notified but the phone
  /// is not allowed to, so a notification or a ring only shows while the app is
  /// open. That is no use when an agent is waiting on a closed app, so Overview
  /// says so rather than leaving it in Settings to be found.
  bool get blocked =>
      Platform.isIOS && Settings.instance.notifications && !allowed;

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
      _callChannel.setMethodCallHandler(_fromCall);
    }
    await Ringer.install();
    // The account's tone, so a new or reinstalled phone rings with it too.
    try {
      await Settings.instance.setRingTone(
        (await Api.instance.reach()).ringTone,
      );
    } catch (_) {}
    if (Platform.isAndroid) {
      Ringer.listen(_ringFromAndroid);
      await Ringer.askAndroidNotifications();
      final first = await Ringer.initialAndroidRing();
      if (first != null) _ringFromAndroid(first);
    }
    await refreshStatus();
    // The phone is asked on the first sign-in. Being reached is what the app is
    // for, and a switch in Settings is no use to someone who never goes looking
    // for it. An iPhone asks once in the life of an install; after that only its
    // own settings can change the answer, which is what [blocked] is for.
    if (Platform.isIOS &&
        status == 'notDetermined' &&
        Settings.instance.notifications) {
      await requestPermission();
    }
    if (allowed) {
      await _channel.invokeMethod('register').catchError((_) => null);
    }
    await register();
    // A notification or call that opened the app.
    if (Platform.isIOS) {
      final tap = await _channel
          .invokeMethod<Map>('initialTap')
          .catchError((_) => null);
      if (tap != null) await _fromTap(Map<String, dynamic>.from(tap));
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
    _statusKnown = true;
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
    // An address can arrive before the permission is known. Saying "off" then
    // would make the service forget this phone; [start] registers once it knows.
    if (Platform.isIOS && !_statusKnown) return;
    // Where to send a push that puts the card up by itself.
    String? liveStartToken;
    if (Platform.isIOS && on) {
      try {
        liveStartToken = await const MethodChannel('io.assentry.app/live')
            .invokeMethod<String>('startToken');
      } catch (_) {}
    }
    // The card on screen now, if any, so the service can ring it.
    Map<dynamic, dynamic>? card;
    if (Platform.isIOS && on) {
      try {
        card = await const MethodChannel('io.assentry.app/live')
            .invokeMapMethod<dynamic, dynamic>('card');
      } catch (_) {}
    }
    try {
      await Api.instance.put('/me/device', {
        'platform': Platform.isIOS ? 'ios' : 'android',
        // Not sent while iPhone hasn't given one, so a saved one is kept.
        if (_pushToken != null || !on || !Platform.isIOS)
          'pushToken': on ? _pushToken : null,
        // A ring goes to the VoIP address when there is one, so it arrives as a
        // call. Switched off, the service is told neither address.
        if (Platform.isIOS) 'voipToken': on ? _voipToken : null,
        if (Platform.isIOS)
          'apnsEnv': _apnsProduction ? 'production' : 'sandbox',
        // Left out when iPhone hasn't handed one over yet, so the address the
        // service already has is kept. Switched off, it is cleared.
        if (Platform.isIOS && (liveStartToken != null || !on))
          'liveStartToken': liveStartToken,
        // This build carries silence.caf, so the service may keep the card
        // dropped down with alerts that make no sound.
        if (Platform.isIOS) 'liveQuiet': true,
        if (card != null) 'liveCardToken': card['token'],
        if (card != null) 'liveCardItemId': card['requestId'],
        'timeZone': ?await _timeZone(),
      });
    } on ApiError catch (e) {
      debugPrint('[push] register failed: ${e.message}');
    }
  }

  /// A ring that arrived as a call, from ios/Runner/CallRing.swift.
  Future<dynamic> _fromCall(MethodCall call) async {
    switch (call.method) {
      case 'voipToken':
        _voipToken = call.arguments as String?;
        await register();
      case 'answer':
        // Answered on the call screen: the request itself, the same place a
        // tapped notification goes.
        _openFromPayload(Map<String, dynamic>.from(call.arguments as Map));
    }
    return null;
  }

  /// Takes a ring off the lock screen once it has been dealt with elsewhere, or
  /// once it is too late to deal with. Harmless when there is no call.
  Future<void> endCall(String ringId) async {
    if (!Platform.isIOS) return;
    await _callChannel
        .invokeMethod('end', {'id': ringId})
        .catchError((_) => null);
  }

  Future<dynamic> _fromNative(MethodCall call) async {
    switch (call.method) {
      case 'token':
        _pushToken = call.arguments as String?;
        await register();
      case 'tap':
        await _fromTap(Map<String, dynamic>.from(call.arguments as Map));
      // No 'ring' case any more: a ring push is shown by iOS as the banner it
      // would have shown on the lock screen, wherever the app is. Routing it
      // here as well would be the second way of presenting one event, which is
      // the thing this is meant to stop.
    }
  }

  /// A notification was acted on. A button answers it where it stands; a tap
  /// on the notification itself opens the request, as it always has.
  Future<void> _fromTap(Map<String, dynamic> p) async {
    final action = p['action'] as String?;
    if (action == null) {
      _openFromPayload(p);
      return;
    }
    await _answer(p, action);
  }

  /// Allow or Not now, pressed on the notification. Only a sign-in carries
  /// these buttons, so only a sign-in is answered here: a detail has to be
  /// typed and a permission renewed, and a button that cannot finish the job
  /// would be a button that lies.
  ///
  /// If it does not go through - the ten minutes are up, or the phone is
  /// offline - nothing is faked. The request is left as it was, so the
  /// service keeps reaching the person about it, and the screen is opened so
  /// the real state is there when they next look.
  Future<void> _answer(Map<String, dynamic> p, String action) async {
    final a = p['assentry'] is Map
        ? Map<String, dynamic>.from(p['assentry'] as Map)
        : p;
    final kind = a['kind'] as String?;
    final itemId = a['itemId'] as String?;
    if (kind != 'site' || itemId == null) return;
    final done = await answerSite(
      itemId: itemId,
      action: action,
      ringId: a['id'] as String?,
    );
    // It did not go through, so the request is still there to be dealt with.
    if (!done) _openFromPayload(p);
  }

  /// Allow or Not now for a waiting sign-in, pressed somewhere that is not the
  /// app: a notification button, or the Live Activity's own card. Returns
  /// whether the service took it.
  ///
  /// Nothing is faked when it fails. The request is left exactly as it was, so
  /// the service carries on reaching the person about it rather than everyone
  /// believing it was settled.
  Future<bool> answerSite({
    required String itemId,
    required String action,
    String? ringId,
  }) async {
    if (!Auth.instance.signedIn) return false;
    if (ringId != null && ringId.isNotEmpty) {
      await Api.instance
          .post('/me/rings/$ringId/answered')
          .catchError((_) => <String, dynamic>{});
    }
    try {
      await Api.instance.post(
        '/me/sites/$itemId/${action == 'allow' ? 'allow' : 'decline'}',
      );
      await Store.instance.refreshDashboard();
      return true;
    } catch (e) {
      debugPrint('[push] $action did not go through: $e');
      return false;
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
    // Being told what agents did is news, not a question: there is nothing to
    // answer, so it opens the history rather than a request screen.
    if (kind == 'activity') {
      Future.delayed(const Duration(milliseconds: 400), () {
        Nav.activityTab.value = 0;
        Nav.goTab(Nav.activity);
      });
      return;
    }
    // A ring the person tapped: it rang already, so it's answered and the screen stays quiet.
    final ringId = a['type'] == 'ring' ? a['id'] as String? : null;
    // Let the first frame settle when the tap launched the app.
    Future.delayed(
      const Duration(milliseconds: 400),
      () => RequestScreen.show(kind: kind, itemId: itemId, ringId: ringId),
    );
  }

  // ---- Rings ----

  /// Android: the full-screen ring was opened (or tapped). It rings on screen until answered.
  void _ringFromAndroid(Map<String, dynamic> r) {
    if (!Auth.instance.signedIn) return;
    final id = '${r['id'] ?? ''}';
    if (id.isNotEmpty) Settings.instance.markRingShown(id);
    Future.delayed(const Duration(milliseconds: 400), () {
      RequestScreen.show(
        kind: '${r['kind']}',
        itemId: '${r['itemId']}',
        ringId: id.isEmpty ? null : id,
        title: '${r['title'] ?? ''}',
        body: '${r['body'] ?? ''}',
        agentName: (r['agentName'] as String?)?.isEmpty ?? true
            ? null
            : r['agentName'] as String?,
      );
    });
  }

  /// A ring to show now: full screen and ringing if the app is open; on Android in the
  /// background, the full-screen ringing notification.
  void _ring(Ring r) {
    if (!Auth.instance.signedIn || r.kind.isEmpty || r.itemId.isEmpty) return;
    if (Settings.instance.shownRings.contains(r.id)) return;
    Settings.instance.markRingShown(r.id);
    final open =
        WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed;
    if (!open && Platform.isAndroid) {
      Ringer.showAndroid({
        'id': r.id,
        'kind': r.kind,
        'itemId': r.itemId,
        'title': r.title.isEmpty ? 'Your agent needs you' : r.title,
        'body': r.body,
        'agentName': r.agentName ?? '',
      });
      return;
    }
    if (!open) return;
    // On iPhone a ring is a notification wherever the app is: the same banner
    // on the lock screen, in another app, and here. Taking over the screen
    // only when the app happened to be open made one event feel like two
    // different things. Tapping the banner opens this screen.
    //
    // With notifications off there is no banner, so the app still shows the
    // ring itself: otherwise the person would get nothing at all.
    if (Platform.isIOS && on) return;
    RequestScreen.show(
      kind: r.kind,
      itemId: r.itemId,
      ringId: r.id,
      title: r.title,
      body: r.body,
      agentName: r.agentName,
    );
  }

  /// Rings the service started, found by the app's own check (no push keys needed for this).
  void onRings(List<Ring> rings) {
    final next = rings
        .where((r) => !Settings.instance.shownRings.contains(r.id))
        .firstOrNull;
    if (next != null) _ring(next);
  }
}
