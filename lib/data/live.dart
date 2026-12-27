import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' show AppLifecycleState, WidgetsBinding;

import '../core/haptics.dart';
import '../screens/call/request_screen.dart';
import 'api.dart';
import 'models.dart';
import 'push.dart';
import 'ring.dart';
import 'store.dart';

/// The wording for what's waiting, shared by the Overview card and the phone's status area.
String sitesWaitingLine(int n) =>
    n == 1 ? '1 site is waiting for you' : '$n sites are waiting for you';
String permissionsWaitingLine(int n) =>
    n == 1 ? '1 agent needs your permission' : '$n agents need your permission';
String detailsWaitingLine(int n) =>
    n == 1 ? '1 detail needs your attention' : '$n details need your attention';

/// How long a sign-in can be answered in. The service decides this; the card
/// only counts down to it, so the two must say the same thing. Kept beside the
/// countdown rather than hidden in a screen, since the number is the point.
const askWindow = Duration(minutes: 10);

/// What's waiting, kept up in the phone's status area while there is something:
/// the Dynamic Island and lock screen on iPhone (a Live Activity), a Live Update
/// chip in the status bar on Android 16 (a pinned notification on older Android).
///
/// One ask at a time, the oldest first, because it is the one about to lapse.
/// A card that counted things left the person no better off than the badge:
/// it could not say who was asking or how long was left, and there was nothing
/// singular for a button to answer.
///
/// It follows the app's own data, so it never shows more than the app does, and
/// goes away as soon as nothing is waiting or the person signs out.
class LiveStatus {
  LiveStatus._();
  static const _channel = MethodChannel('io.assentry.app/live');
  static String? _shown;

  /// The ask last brought up on screen inside the app.
  static String? _raised;

  /// Set once the card has been taken down, so that is asked for only once. A
  /// push can put a card up without this app having sent it, so "we showed
  /// nothing" is not the same as "there is nothing on screen".
  static bool _cleared = false;

  /// Whether the phone will show the card at all. iOS asks the first time one
  /// is started and remembers a no; after that nothing appears, anywhere, with
  /// no error and nothing in the app to say so. Null until it has been asked.
  static bool? allowed;

  /// Asks the phone. Worth repeating when the app comes back to the front,
  /// since the person may have just changed it in Settings.
  static Future<void> refreshAllowed() async {
    if (!Platform.isIOS) return;
    try {
      allowed = await _channel.invokeMethod<bool>('enabled');
    } catch (_) {}
  }

  /// Starts following the app's data. [onOpen] gets "activity" or "profile" when the person taps it.
  static Future<void> start(void Function(String place) onOpen) async {
    if (!Platform.isIOS && !Platform.isAndroid) return;
    _channel.setMethodCallHandler((call) async {
      switch (call.method) {
        case 'startToken':
          await Push.instance.register();
        case 'open':
          await Ringer.stop();
          onOpen('${call.arguments}');
        case 'answer':
          // Allow or Not now, pressed on the card itself.
          final a = Map<String, dynamic>.from(call.arguments as Map);
          final id = a['requestId'] as String?;
          final answer = a['answer'] as String?;
          if (id == null || id.isEmpty || answer == null) return;
          if (answer == 'decline-permission') {
            if (!await _declinePermission(id)) onOpen('renew/$id');
            return;
          }
          final done = await Push.instance.answerSite(
            itemId: id,
            action: answer,
          );
          // It did not go through, so nothing is pretended: the card stays as
          // it was and the app opens on the request when the person looks.
          if (!done) onOpen('activity');
      }
    });
    await refreshAllowed();
    Store.instance.removeListener(_sync);
    Store.instance.addListener(_sync);
    _sync();
    try {
      final first = await _channel.invokeMethod<String>('initialOpen');
      if (first != null) onOpen(first);
    } catch (_) {}
  }

  /// Forgets what is on screen without touching the screen itself. Only for
  /// tests, which share one instance and would otherwise inherit each other's
  /// idea of what has already been sent.
  @visibleForTesting
  static void forget() {
    _shown = null;
    _raised = null;
    _cleared = false;
    allowed = null;
  }

  /// Signed out: nothing about the account stays on screen.
  static Future<void> stop() async {
    Store.instance.removeListener(_sync);
    _shown = null;
    await Ringer.stop();
    try {
      await _channel.invokeMethod('end');
    } catch (_) {}
  }

  static void _sync() => show(Store.instance.notices);

  /// The sign-in to put on the card: the one asked for longest ago, since it
  /// is the one with least time left on it. Anything already past its window
  /// is skipped, because it cannot be answered any more.
  static SiteRow? _soonest() {
    final pending = (Store.instance.sites?.pending ?? const <SiteRow>[])
        .where((r) => r.allowedAt == null)
        .where((r) => r.requestedAt.add(askWindow).isAfter(DateTime.now()))
        .toList();
    if (pending.isEmpty) return null;
    pending.sort((a, b) => a.requestedAt.compareTo(b.requestedAt));
    return pending.first;
  }

  static Future<bool> _declinePermission(String id) async {
    try {
      await Api.instance.post('/me/permission-requests/$id/decline');
      await Store.instance.refreshDashboard();
      return true;
    } catch (e) {
      debugPrint('[live] decline did not go through: $e');
      return false;
    }
  }

  /// The permission an agent is waiting for, oldest first, inside the same
  /// window as a sign-in.
  static PermissionAsk? _permission(Notices n) {
    final pending = n.permissions
        .where(
          (p) => p.requestedAt?.add(askWindow).isAfter(DateTime.now()) ?? false,
        )
        .toList();
    if (pending.isEmpty) return null;
    pending.sort((a, b) => a.requestedAt!.compareTo(b.requestedAt!));
    return pending.first;
  }

  /// With the app in front, the same card comes up on screen. Once for each
  /// ask: one the person has put away stays away. One that has just arrived
  /// rings and vibrates until it is answered or put away.
  static void _showInApp(String id, String kind, DateTime requestedAt) {
    if (id == _raised) return;
    final state = WidgetsBinding.instance.lifecycleState;
    if (state != AppLifecycleState.resumed) return;
    _raised = id;
    Haptics.press();
    RequestScreen.show(
      kind: kind,
      itemId: id,
      ring:
          DateTime.now().difference(requestedAt) <= const Duration(minutes: 1),
    );
  }

  static Future<void> show(Notices n) async {
    var row = _soonest();
    var ask = _permission(n);
    // One ask on the card: whichever has been waiting longest.
    if (row != null && ask != null) {
      if (ask.requestedAt!.isBefore(row.requestedAt)) {
        row = null;
      } else {
        ask = null;
      }
    }
    // Nothing that can still be answered: the card has nothing to count down
    // to, so it goes rather than sitting there finished.
    if (row == null && ask == null) {
      // Nothing known yet is not the same as nothing waiting.
      // Both lists, not one: they load side by side, and a card for a missing
      // permission was taken down whenever the sites arrived first.
      final unknown =
          Store.instance.sites == null || !Store.instance.noticesKnown;
      if (_shown == null && (_cleared || unknown)) return;
      _shown = null;
      _cleared = true;
      await Ringer.stop();
      try {
        await _channel.invokeMethod('end');
      } catch (_) {}
      return;
    }

    final id = row?.id ?? ask!.id;
    final requestedAt = row?.requestedAt ?? ask!.requestedAt!;
    final agent = row != null
        ? row.agent
        : AgentRef(
            id: ask!.agent.id,
            platform: ask.agent.platform,
            label: ask.agent.label,
          );
    // A site may arrive with no domain, and in theory with no name: the card
    // must still say something, and must never print "null" at a person.
    final domain =
        (row != null ? row.site.domain : ask!.siteDomain)?.trim() ?? '';
    final named = (row != null ? row.site.name : ask!.siteName)?.trim() ?? '';
    final site = named.isNotEmpty
        ? named
        : (domain.isNotEmpty ? domain : 'a site');
    // The domain rides with the name, as it does in every notification: a
    // name alone can be anyone's, and the domain is what tells the person who
    // they are really dealing with.
    final shown =
        domain.isNotEmpty && domain.toLowerCase() != site.toLowerCase()
        ? '$site ($domain)'
        : site;
    final kind = ask == null ? null : (ask.grant == null ? 'setup' : 'renew');
    // A permission can be asked for with no site behind it. Worded short:
    // the card has one line for this.
    final noSite = ask != null && site == 'a site';
    final headline = switch (kind) {
      'setup' =>
        noSite ? 'needs your permission' : 'needs permission for $shown',
      'renew' =>
        noSite ? 'needs its permission renewed' : 'needs renewal for $shown',
      _ => 'wants to sign in to $shown',
    };
    final deadline = requestedAt.add(askWindow);
    // Everything else waiting, counted but not spelled out.
    final more = (n.permissions.length + n.sites + n.count - 1)
        .clamp(0, 99)
        .toInt();
    final key = '$id|$more';
    if (key == _shown) return;
    _shown = key;
    _cleared = false;
    // "Your Claude agent (Personal Auth assistant)". The platform says what
    // kind of agent it is, which is what a person recognises; the label says
    // which one, which is what they need once they have several. Neither on
    // its own is enough, and the label alone reads like a company.
    final who = agent?.phrase ?? 'Your agent';
    final label = agent?.label?.trim() ?? '';
    final agentLine =
        label.isNotEmpty && !who.toLowerCase().contains(label.toLowerCase())
        ? '$who ($label)'
        : who;
    final platform = agent?.platform ?? '';
    final short = platform == 'other'
        ? 'Agent'
        : (platformLabels[platform] ?? 'Agent');
    try {
      final onScreen = await _channel.invokeMethod<bool>('update', {
        'agent': agentLine,
        // One word for the row that shows the three parties: "Claude".
        'agentShort': short,
        'site': site,
        'domain': domain,
        // Reads straight on from the agent line above it: "Your Claude
        // agent (Personal Auth assistant) wants to sign in to oppX
        // (oppx.com)". One sentence, set in the card's two sizes.
        'headline': headline,
        'startedAt': requestedAt.millisecondsSinceEpoch,
        'deadline': deadline.millisecondsSinceEpoch,
        'requestId': id,
        'opens': ask == null ? 'activity' : 'overview',
        'more': more,
        'ask': ?kind,
      });
      // Already there means a push put it up, so it is not news to the phone.
      debugPrint('[live] card ${onScreen == true ? 'kept' : 'started'}');
    } catch (_) {
      _shown = null;
      return;
    }
    _showInApp(id, ask == null ? 'site' : 'permission', requestedAt);
  }
}
