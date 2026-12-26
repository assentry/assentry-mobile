import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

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

  /// The sign-in the card is ringing for, or last rang for. One ring each: the
  /// card is redrawn when the count behind it changes, and that is not news.
  static String? _rang;

  /// Set once the card has been taken down, so that is asked for only once. A
  /// push can put a card up without this app having sent it, so "we showed
  /// nothing" is not the same as "there is nothing on screen".
  static bool _cleared = false;

  /// Only a sign-in that has just arrived rings. Opening the app on one that
  /// has sat for minutes shows the card without startling anyone.
  static const _fresh = Duration(minutes: 1);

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
    _rang = null;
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

  /// Our own ring, alongside the card: a Live Activity makes no sound when it
  /// starts, but we are the ones starting it, so we know when to ring. Android
  /// has its own ringing notification.
  static Future<void> _ring(SiteRow row) async {
    if (Platform.isAndroid || allowed == false || row.id == _rang) return;
    // The one that was ringing has left the card.
    if (_rang != null) await Ringer.stop();
    _rang = row.id;
    if (DateTime.now().difference(row.requestedAt) > _fresh) return;
    await Ringer.start();
  }

  static Future<void> show(Notices n) async {
    final row = _soonest();
    // Nothing that can still be answered: the card has nothing to count down
    // to, so it goes rather than sitting there finished.
    if (row == null) {
      // Nothing known yet is not the same as nothing waiting.
      if (_shown == null && (_cleared || Store.instance.sites == null)) return;
      _shown = null;
      _cleared = true;
      await Ringer.stop();
      try {
        await _channel.invokeMethod('end');
      } catch (_) {}
      return;
    }

    // A site may arrive with no domain, and in theory with no name: the card
    // must still say something, and must never print "null" at a person.
    final domain = row.site.domain?.trim() ?? '';
    final named = row.site.name.trim();
    final site = named.isNotEmpty
        ? named
        : (domain.isNotEmpty ? domain : 'a site');
    // The domain rides with the name, as it does in every notification: a
    // name alone can be anyone's, and the domain is what tells the person who
    // they are really dealing with.
    final shown = domain.isNotEmpty && domain.toLowerCase() != site.toLowerCase()
        ? '$site ($domain)'
        : site;
    final deadline = row.requestedAt.add(askWindow);
    // Everything else waiting, counted but not spelled out.
    final more =
        (n.permissions.length + n.sites + n.count - 1).clamp(0, 99).toInt();
    final key = '${row.id}|$more';
    if (key == _shown) return;
    _shown = key;
    _cleared = false;
    // "Your Claude agent (Personal Auth assistant)". The platform says what
    // kind of agent it is, which is what a person recognises; the label says
    // which one, which is what they need once they have several. Neither on
    // its own is enough, and the label alone reads like a company.
    final who = row.agent?.phrase ?? 'Your agent';
    final label = row.agent?.label?.trim() ?? '';
    final agentLine = label.isNotEmpty && !who.toLowerCase().contains(label.toLowerCase())
        ? '$who ($label)'
        : who;
    final platform = row.agent?.platform ?? '';
    final short = platform == 'other' ? 'Agent' : (platformLabels[platform] ?? 'Agent');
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
        'headline': 'wants to sign in to $shown',
        'startedAt': row.requestedAt.millisecondsSinceEpoch,
        'deadline': deadline.millisecondsSinceEpoch,
        'requestId': row.id,
        'opens': 'activity',
        'more': more,
      });
      // Already there means it has already rung.
      if (onScreen == true) _rang = row.id;
    } catch (_) {
      _shown = null;
      return;
    }
    await _ring(row);
  }
}
