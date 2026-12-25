import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/haptics.dart';
import '../../core/theme.dart';
import '../../data/api.dart';
import '../../data/push.dart';
import '../../data/models.dart';
import '../../data/ring.dart';
import '../../data/store.dart';
import '../../ui/brand.dart';
import '../../ui/nav.dart';
import '../../ui/texture.dart';
import '../../ui/toast.dart';
import '../../ui/widgets.dart';
import '../agents/permission_sheet.dart';
import 'fill_in_sheet.dart';
import '../profile/value_input.dart';

/// What an agent is waiting on, full screen: who, what, and two large buttons. Shown when the
/// system rings the phone, or when a notification about it is opened. Nothing here starts a ring.
class RequestScreen extends StatefulWidget {
  const RequestScreen({
    super.key,
    required this.kind,
    required this.itemId,
    this.ringId,
    this.title,
    this.body,
    this.agentName,
    this.ringing = false,
  });

  /// "site", "request" or "suggestion".
  final String kind;
  final String itemId;
  final String? ringId;
  final String? title;
  final String? body;
  final String? agentName;

  /// Plays the ring while showing (a live ring, not one the person already tapped).
  final bool ringing;

  static bool _open = false;

  /// Opens over everything, once: a second ring while one is showing waits its turn.
  static Future<void> show({
    required String kind,
    required String itemId,
    String? ringId,
    String? title,
    String? body,
    String? agentName,
    bool ringing = false,
  }) async {
    final nav = Nav.root.currentState;
    if (nav == null || _open) return;
    _open = true;
    try {
      await nav.push(
        PageRouteBuilder(
          settings: const RouteSettings(name: 'request'),
          opaque: true,
          transitionDuration: const Duration(milliseconds: 260),
          pageBuilder: (_, _, _) => RequestScreen(
            kind: kind,
            itemId: itemId,
            ringId: ringId,
            title: title,
            body: body,
            agentName: agentName,
            ringing: ringing,
          ),
          transitionsBuilder: (_, a, _, child) => SlideTransition(
            position: Tween(
              begin: const Offset(0, 1),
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
    if (widget.ringing) Ringer.start();
    _load();
  }

  @override
  void dispose() {
    if (widget.ringing) Ringer.stop();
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
        final who = view?.who ?? widget.agentName ?? 'Your agent';
        final what =
            view?.what ?? (_loading ? '' : 'This is no longer waiting.');
        return AnnotatedRegion<SystemUiOverlayStyle>(
          value: SystemUiOverlayStyle.light,
          child: Scaffold(
            backgroundColor: GT.band,
            body: Stack(
              children: [
                const Positioned.fill(child: GridTexture()),
                SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(24, 4, 24, 28),
                    child: Column(
                      children: [
                        Row(
                          children: [
                            // The full logo, not just the A.
                            Wordmark(
                              size: 16,
                              color: GT.bandInk.withValues(alpha: 0.7),
                            ),
                            const Spacer(),
                            TextButton(
                              onPressed: _close,
                              child: Text(
                                'Later',
                                style: T.body(
                                  color: GT.bandInk,
                                  weight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const Spacer(),
                        // Like an incoming call: who, pulsing, then one line on what they want.
                        _Pulse(
                          child: Container(
                            width: 108,
                            height: 108,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: GT.bandInk.withValues(alpha: 0.14),
                              shape: BoxShape.circle,
                            ),
                            child: Text(
                              who.isEmpty
                                  ? 'A'
                                  : who.characters.first.toUpperCase(),
                              style: T
                                  .display(color: GT.bandInk)
                                  .copyWith(fontSize: 44),
                            ),
                          ),
                        ),
                        const SizedBox(height: 28),
                        Text(
                          who,
                          textAlign: TextAlign.center,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: T
                              .display(color: GT.bandInk)
                              .copyWith(fontSize: 30),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          what,
                          textAlign: TextAlign.center,
                          maxLines: 2,
                          style: T
                              .body(color: GT.bandInk.withValues(alpha: 0.8))
                              .copyWith(fontSize: 17),
                        ),
                        if (view?.domain case final d?) ...[
                          const SizedBox(height: 6),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.lock_outline_rounded,
                                size: 14,
                                color: GT.bandInk.withValues(alpha: 0.6),
                              ),
                              const SizedBox(width: 4),
                              Flexible(
                                child: Text(
                                  d,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: T.secondary(
                                    color: GT.bandInk.withValues(alpha: 0.6),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                        if (view?.extra != null) ...[
                          const SizedBox(height: 14),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color: GT.bandInk.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              view!.extra!,
                              textAlign: TextAlign.center,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: T.secondary(
                                color: GT.bandInk,
                                weight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                        const Spacer(flex: 2),
                        if (_loading)
                          SizedBox(
                            height: 108,
                            child: Center(
                              child: ALoader(size: 48, color: GT.bandInk),
                            ),
                          )
                        else if (view == null)
                          _RoundButton(
                            'Close',
                            icon: Icons.close_rounded,
                            color: GT.bandInk.withValues(alpha: 0.2),
                            onTap: _close,
                          )
                        else
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                            children: [
                              _RoundButton(
                                view.no,
                                icon: Icons.close_rounded,
                                color: GT.danger,
                                onTap: _busy ? null : view.onNo,
                              ),
                              _RoundButton(
                                view.yes,
                                icon: view.yesIcon,
                                color: GT.success,
                                busy: _busy,
                                onTap: view.onYes,
                              ),
                            ],
                          ),
                      ],
                    ),
                  ),
                ),
              ],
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
          who: row.agent?.name ?? 'Your agent',
          what: 'wants to sign in to ${row.site.name}',
          domain: row.site.domain,
          extra: row.asksFor.isEmpty
              ? null
              : 'Asks for: ${row.asksFor.map((f) => f.label).join(', ')}',
          yes: 'Allow',
          no: 'Decline',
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
            who: r.site.name,
            domain: r.site.domain,
            what: 'asks for your ${r.label}',
            yes: 'Share',
            yesIcon: Icons.ios_share_rounded,
            no: 'Dismiss',
            onYes: () => _do(
              () => Api.instance.post('/me/requests/${r.id}/share'),
              'Shared with ${r.site.name}',
            ),
            onNo: dismiss,
          ),
          'approve' => _View(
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
            who: r.site.name,
            domain: r.site.domain,
            what: 'asks for your ${r.label}',
            yes: 'Fill in',
            yesIcon: Icons.edit_rounded,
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
    if (widget.ringing) Ringer.stop();
    await PermissionSheet.show(context, ask.agent, existing: ask.grant);
    await Store.instance.refreshDashboard();
    final still = Store.instance.notices.permissions.any((p) => p.id == ask.id);
    if (!still && mounted) _close();
  }

  /// Fill in on the spot: the detail's input in a sheet over the ring, saved to Profile
  /// with approval on, which answers the site. Details Profile doesn't know about yet
  /// still open on Profile.
  Future<void> _fillIn(String key, String label) async {
    if (widget.ringing) Ringer.stop();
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
    required this.who,
    required this.what,
    required this.yes,
    required this.no,
    required this.onYes,
    required this.onNo,
    this.extra,
    this.domain,
    this.yesIcon = Icons.check_rounded,
  });

  /// Who is asking, shown like a caller's name.
  final String who;

  /// What they want, in one short line.
  final String what;

  /// Only what's needed to decide: the details a site asks for, or the suggested value.
  final String? extra;

  /// The site's web address, so the person can see exactly which site it is.
  final String? domain;
  final String yes;
  final String no;
  final IconData yesIcon;
  final VoidCallback onYes;
  final VoidCallback onNo;
}

/// A round answer button like a phone call's, with its word underneath.
class _RoundButton extends StatelessWidget {
  const _RoundButton(
    this.label, {
    required this.icon,
    required this.color,
    required this.onTap,
    this.busy = false,
  });
  final String label;
  final IconData icon;
  final Color color;
  final VoidCallback? onTap;
  final bool busy;

  @override
  Widget build(BuildContext context) => Pressable(
    semantics: label,
    onTap: busy ? null : onTap,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 76,
          height: 76,
          alignment: Alignment.center,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          child: busy
              ? const SizedBox(
                  width: 26,
                  height: 26,
                  child: ALoader(size: 26, color: Colors.white),
                )
              : Icon(icon, size: 36, color: Colors.white),
        ),
        const SizedBox(height: 10),
        Text(
          label,
          style: T.body(color: GT.bandInk, weight: FontWeight.w600),
        ),
      ],
    ),
  );
}

/// Soft rings spreading out from the caller, like a phone ringing. Still when the phone
/// asks for less motion.
class _Pulse extends StatefulWidget {
  const _Pulse({required this.child});
  final Widget child;
  @override
  State<_Pulse> createState() => _PulseState();
}

class _PulseState extends State<_Pulse> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2400),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _c.stop();
    } else if (!_c.isAnimating) {
      _c.repeat();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 200,
    height: 200,
    child: AnimatedBuilder(
      animation: _c,
      builder: (context, child) => Stack(
        alignment: Alignment.center,
        children: [
          for (final offset in const [0.0, 0.5])
            Builder(
              builder: (_) {
                final t = (_c.value + offset) % 1.0;
                return Container(
                  width: 108 + 92 * t,
                  height: 108 + 92 * t,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: GT.bandInk.withValues(alpha: 0.35 * (1 - t)),
                      width: 2,
                    ),
                  ),
                );
              },
            ),
          child!,
        ],
      ),
      child: widget.child,
    ),
  );
}
