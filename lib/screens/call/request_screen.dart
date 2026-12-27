import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/haptics.dart';
import '../../data/api.dart';
import '../../data/live.dart';
import '../../data/push.dart';
import '../../data/ring.dart';
import '../../data/models.dart';
import '../../data/store.dart';
import '../../ui/ask_card.dart';
import '../../ui/nav.dart';
import '../../ui/toast.dart';
import '../../ui/brand.dart';
import '../agents/permission_sheet.dart';
import 'fill_in_sheet.dart';
import '../profile/value_input.dart';

/// What an agent is waiting on, on a card over whatever is showing. Opens by itself when
/// something arrives while the app is in use, and when a notification about it is tapped.
class RequestScreen extends StatefulWidget {
  const RequestScreen({
    super.key,
    required this.kind,
    required this.itemId,
    this.ringId,
    this.title,
    this.body,
    this.agentName,
    this.ring = false,
  });

  /// "site", "request" or "suggestion".
  final String kind;
  final String itemId;
  final String? ringId;
  final String? title;
  final String? body;
  final String? agentName;

  /// Rings and vibrates while the card is up: for one that has just arrived.
  final bool ring;

  static bool _open = false;

  /// Opens over everything, once: a second ring while one is showing waits its turn.
  static Future<void> show({
    required String kind,
    required String itemId,
    String? ringId,
    String? title,
    String? body,
    String? agentName,
    bool ring = false,
  }) async {
    final nav = Nav.root.currentState;
    if (nav == null || _open) return;
    _open = true;
    try {
      await nav.push(
        PageRouteBuilder(
          settings: const RouteSettings(name: 'request'),
          opaque: false,
          barrierColor: Colors.black54,
          transitionDuration: const Duration(milliseconds: 260),
          pageBuilder: (_, _, _) => RequestScreen(
            kind: kind,
            itemId: itemId,
            ringId: ringId,
            title: title,
            body: body,
            agentName: agentName,
            ring: ring,
          ),
          transitionsBuilder: (_, a, _, child) => SlideTransition(
            position: Tween(
              begin: const Offset(0, -1),
              end: Offset.zero,
            ).animate(CurvedAnimation(parent: a, curve: Curves.easeOutCubic)),
            child: child,
          ),
        ),
      );
    } finally {
      _open = false;
    }
  }

  @override
  State<RequestScreen> createState() => _RequestScreenState();
}

class _RequestScreenState extends State<RequestScreen> {
  bool _busy = false;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    if (widget.ringId != null) {
      Api.instance
          .post('/me/rings/${widget.ringId}/answered')
          .catchError((_) => <String, dynamic>{});
      // This ring is in front of the person now, so whatever is still ringing
      // elsewhere for it should stop: on iPhone, the call on the lock screen.
      Push.instance.endCall(widget.ringId!);
      HapticFeedback.heavyImpact();
    }
    if (widget.ring) Ringer.start();
    _load();
  }

  @override
  void dispose() {
    if (widget.ring) Ringer.stop();
    super.dispose();
  }

  Future<void> _load() async {
    await Future.wait([
      Store.instance.refreshActivity(),
      Store.instance.refreshProfile(),
    ]);
    if (mounted) setState(() => _loading = false);
  }

  void _close() => Navigator.of(context).pop();

  Future<void> _do(Future<void> Function() fn, String done) async {
    setState(() => _busy = true);
    try {
      await fn();
      Haptics.press();
      await Future.wait([
        Store.instance.refreshActivity(),
        Store.instance.refreshProfile(),
        Store.instance.refreshDashboard(),
      ]);
      if (mounted) _close();
      Toast.show(done);
    } on ApiError catch (e) {
      Toast.show(e.forPeople, error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Store.instance,
      builder: (context, _) {
        final view = _loading ? null : _view();
        // Answered somewhere else: nothing left to ring about.
        if (widget.ring && !_loading && view == null) Ringer.stop();
        return GestureDetector(
          // A tap off the card, or a swipe up, leaves it for later.
          behavior: HitTestBehavior.opaque,
          onTap: _close,
          onVerticalDragEnd: (d) {
            if ((d.primaryVelocity ?? 0) < 0) _close();
          },
          child: SafeArea(
            child: Align(
              alignment: Alignment.topCenter,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
                child: GestureDetector(
                  onTap: () {},
                  child: view != null
                      ? AskCard(
                          from: view.from,
                          to: view.to,
                          line: view.who,
                          headline: view.domain == null
                              ? view.what
                              : '${view.what} (${view.domain})',
                          note: view.extra,
                          deadline: view.deadline,
                          no: view.no,
                          yes: view.yes,
                          busy: _busy,
                          onNo: view.onNo,
                          onYes: view.onYes,
                        )
                      : _loading
                      ? ALoader(size: 48, color: Colors.white)
                      : AskCard(
                          from: 'Agent',
                          to: 'Site',
                          line: widget.agentName ?? 'Your agent',
                          headline: 'This is no longer waiting.',
                          no: 'Close',
                          yes: 'OK',
                          onNo: _close,
                          onYes: _close,
                        ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  /// What to show and do for the waiting item, or null when it's no longer waiting.
  _View? _view() {
    final s = Store.instance;
    switch (widget.kind) {
      case 'site':
        final row = s.sites?.pending
            .where((p) => p.id == widget.itemId)
            .firstOrNull;
        if (row == null) return _gone();
        return _View(
          from: _short(row.agent?.platform),
          to: row.site.name,
          deadline: row.requestedAt.add(askWindow),
          who: row.agent?.name ?? 'Your agent',
          what: 'wants to sign in to ${row.site.name}',
          domain: row.site.domain,
          extra: row.asksFor.isEmpty
              ? null
              : 'Asks for: ${row.asksFor.map((f) => f.label).join(', ')}',
          yes: 'Allow',
          no: 'Not now',
          onYes: () => _do(
            () => Api.instance.post('/me/sites/${row.id}/allow'),
            '${row.site.name} allowed',
          ),
          onNo: () => _do(
            () => Api.instance.post('/me/sites/${row.id}/decline'),
            '${row.site.name} declined',
          ),
        );
      case 'permission':
        final ask = s.notices.permissions
            .where((p) => p.id == widget.itemId)
            .firstOrNull;
        if (ask == null) return _gone();
        return _View(
          from: _short(ask.agent.platform),
          to: ask.siteName ?? 'Assentry',
          deadline: ask.requestedAt?.add(askWindow),
          who: ask.agent.name,
          what: ask.grant == null
              ? 'needs a permission to carry on'
              : 'needs its permission renewed',
          domain: ask.siteDomain,
          extra: ask.siteName == null ? null : 'Signing in to ${ask.siteName}',
          yes: ask.grant == null ? 'Set up' : 'Renew',
          no: 'Not now',
          onYes: () => _renew(ask),
          onNo: () => _do(
            () =>
                Api.instance.post('/me/permission-requests/${ask.id}/decline'),
            'Declined',
          ),
        );
      case 'suggestion':
        final data = s.profile;
        final entry = data?.values[widget.itemId];
        if (data == null || entry == null || !entry.suggested) return _gone();
        final field = data.allFields
            .where((f) => f.key == widget.itemId)
            .firstOrNull;
        final key = Api.enc(widget.itemId);
        final label = data.labelFor(widget.itemId);
        return _View(
          from: 'Agent',
          to: 'You',
          who: 'Your agent',
          what: 'suggested your $label',
          extra: field == null
              ? '${entry.value}'
              : describeValue(field, entry.value),
          yes: 'Approve',
          no: 'Remove',
          onYes: () => _do(
            () => Api.instance.post('/me/profile/values/$key/confirm'),
            '$label approved',
          ),
          onNo: () => _do(
            () => Api.instance.del('/me/profile/values/$key'),
            '$label removed',
          ),
        );
      default:
        final r = s.profile?.requests
            .where((x) => x.id == widget.itemId)
            .firstOrNull;
        if (r == null) return _gone();
        void dismiss() => _do(
          () => Api.instance.post('/me/requests/${r.id}/dismiss'),
          'Dismissed',
        );
        return switch (r.action) {
          'share' => _View(
            from: r.site.name,
            to: 'You',
            who: r.site.name,
            domain: r.site.domain,
            what: 'asks for your ${r.label}',
            yes: 'Share',
            no: 'Dismiss',
            onYes: () => _do(
              () => Api.instance.post('/me/requests/${r.id}/share'),
              'Shared with ${r.site.name}',
            ),
            onNo: dismiss,
          ),
          'approve' => _View(
            from: r.site.name,
            to: 'You',
            who: r.site.name,
            domain: r.site.domain,
            what: 'asks for your ${r.label}',
            yes: 'Approve',
            no: 'Dismiss',
            onYes: () => _do(
              () => Api.instance.post(
                '/me/profile/values/${Api.enc(r.key)}/approval',
                {'approved': true},
              ),
              '${r.label} approved',
            ),
            onNo: dismiss,
          ),
          _ => _View(
            from: r.site.name,
            to: 'You',
            who: r.site.name,
            domain: r.site.domain,
            what: 'asks for your ${r.label}',
            yes: 'Fill in',
            no: 'Dismiss',
            onYes: () => _fillIn(r.key, r.label),
            onNo: dismiss,
          ),
        };
    }
  }

  /// Renew (or set up) the agent's permission in a sheet over this screen. Saving it
  /// answers the agent, and the sign-in it was holding goes through.
  Future<void> _renew(PermissionAsk ask) async {
    if (widget.ring) Ringer.stop();
    await PermissionSheet.show(context, ask.agent, existing: ask.grant);
    await Store.instance.refreshDashboard();
    final still = Store.instance.notices.permissions.any((p) => p.id == ask.id);
    if (!still && mounted) _close();
  }

  /// Fill in on the spot: the detail's input in a sheet over the ring, saved to Profile
  /// with approval on, which answers the site. Details Profile doesn't know about yet
  /// still open on Profile.
  Future<void> _fillIn(String key, String label) async {
    if (widget.ring) Ringer.stop();
    final field = Store.instance.profile?.allFields
        .where((f) => f.key == key)
        .firstOrNull;
    if (field == null) {
      _close();
      Nav.goTab(Nav.profile);
      Nav.profileField.value = key;
      return;
    }
    try {
      final saved = await fillInDetail(context, field);
      if (!saved || !mounted) return;
      await _do(() async {}, '$label saved and approved');
    } on ApiError catch (e) {
      Toast.show(e.forPeople, error: true);
    }
  }

  _View? _gone() => null;
}

class _View {
  const _View({
    required this.from,
    required this.to,
    required this.who,
    required this.what,
    required this.yes,
    required this.no,
    required this.onYes,
    required this.onNo,
    this.extra,
    this.domain,
    this.deadline,
  });

  /// The two ends of the card's top row.
  final String from;
  final String to;

  /// Who is asking.
  final String who;

  /// What they want, in one short line.
  final String what;

  /// Only what's needed to decide: the details a site asks for, or the suggested value.
  final String? extra;

  /// The site's web address, so the person can see exactly which site it is.
  final String? domain;

  /// When it can no longer be answered.
  final DateTime? deadline;
  final String yes;
  final String no;
  final VoidCallback onYes;
  final VoidCallback onNo;
}

/// The agent in one word, as the lock screen card has it.
String _short(String? platform) =>
    platform == 'other' ? 'Agent' : (platformLabels[platform] ?? 'Agent');
