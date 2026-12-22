import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/haptics.dart';
import '../../core/theme.dart';
import '../../data/api.dart';
import '../../data/ring.dart';
import '../../data/store.dart';
import '../../ui/format.dart';
import '../../ui/nav.dart';
import '../../ui/texture.dart';
import '../../ui/toast.dart';
import '../../ui/widgets.dart';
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
      Toast.show(e.message, error: true);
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
        return AnnotatedRegion<SystemUiOverlayStyle>(
          value: SystemUiOverlayStyle.light,
          child: Scaffold(
            backgroundColor: GT.band,
            body: Stack(
              children: [
                const Positioned.fill(child: GridTexture()),
                SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Align(
                          alignment: Alignment.centerRight,
                          child: TextButton(
                            onPressed: _close,
                            child: Text(
                              'Later',
                              style: T.body(
                                color: GT.bandInk,
                                weight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                        const Spacer(),
                        Center(
                          child: Container(
                            width: 88,
                            height: 88,
                            decoration: BoxDecoration(
                              color: GT.bandInk.withValues(alpha: 0.12),
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              widget.kind == 'site'
                                  ? Icons.login_rounded
                                  : Icons.smart_toy_outlined,
                              size: 40,
                              color: GT.bandInk,
                            ),
                          ),
                        ),
                        const SizedBox(height: 24),
                        Text(
                          view?.title ?? widget.title ?? 'Your agent needs you',
                          textAlign: TextAlign.center,
                          style: T
                              .display(color: GT.bandInk)
                              .copyWith(fontSize: 26),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          view?.body ??
                              (_loading
                                  ? widget.body ?? ''
                                  : 'This is no longer waiting. It may have been dealt with already.'),
                          textAlign: TextAlign.center,
                          style: T.body(
                            color: GT.bandInk.withValues(alpha: 0.75),
                          ),
                        ),
                        if (view?.value != null) ...[
                          const SizedBox(height: 18),
                          Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: GT.bandInk.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(GT.control),
                            ),
                            child: Text(
                              view!.value!,
                              textAlign: TextAlign.center,
                              style: T.heading(color: GT.bandInk),
                            ),
                          ),
                        ],
                        const Spacer(flex: 2),
                        if (_loading)
                          Center(
                            child: CircularProgressIndicator(color: GT.bandInk),
                          )
                        else if (view == null)
                          _BigButton('Close', filled: true, onTap: _close)
                        else ...[
                          _BigButton(
                            view.yes,
                            filled: true,
                            busy: _busy,
                            onTap: view.onYes,
                          ),
                          const SizedBox(height: 12),
                          _BigButton(view.no, onTap: _busy ? null : view.onNo),
                        ],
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
          title:
              '${row.agent?.name ?? 'Your agent'} wants to sign in to ${row.site.name}',
          body: [
            if (row.site.domain != null)
              '${row.site.domain} · ${ago(row.requestedAt)}',
            row.asksFor.isEmpty
                ? "It doesn't ask for any of your details."
                : 'It asks for: ${row.asksFor.map((f) => f.label + (f.required ? ' (required)' : '')).join(', ')}. It only gets what you allow.',
          ].join('\n'),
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
          title: 'Your agent suggested your $label',
          body: 'Approve it to keep it, or remove it.',
          value: field == null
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
            title: '${r.site.name} asks for your ${r.label}',
            body: "You've filled this in, but your permission doesn't include it. Share it with this site?",
            yes: 'Share with ${r.site.name}',
            no: 'Dismiss',
            onYes: () => _do(
              () => Api.instance.post('/me/requests/${r.id}/share'),
              'Shared with ${r.site.name}',
            ),
            onNo: dismiss,
          ),
          'approve' => _View(
            title: '${r.site.name} asks for your ${r.label}',
            body: "You've filled this in but marked it Not approved, so no site gets it. Approve it to share it with sites that ask?",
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
            title: '${r.site.name} asks for your ${r.label}',
            body:
                'Fill it in and set it to Approved to share it with this site.',
            yes: 'Fill it in',
            no: 'Dismiss',
            onYes: () {
              _close();
              Nav.goTab(Nav.profile);
              Nav.profileField.value = r.key;
            },
            onNo: dismiss,
          ),
        };
    }
  }

  _View? _gone() => null;
}

class _View {
  const _View({
    required this.title,
    required this.body,
    required this.yes,
    required this.no,
    required this.onYes,
    required this.onNo,
    this.value,
  });
  final String title;
  final String body;
  final String? value;
  final String yes;
  final String no;
  final VoidCallback onYes;
  final VoidCallback onNo;
}

class _BigButton extends StatelessWidget {
  const _BigButton(
    this.label, {
    required this.onTap,
    this.filled = false,
    this.busy = false,
  });
  final String label;
  final VoidCallback? onTap;
  final bool filled;
  final bool busy;
  @override
  Widget build(BuildContext context) => Pressable(
    semantics: label,
    onTap: busy ? null : onTap,
    child: Container(
      height: 56,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: filled ? GT.bandInk : Colors.transparent,
        borderRadius: BorderRadius.circular(GT.control + 4),
        border: Border.all(
          color: GT.bandInk.withValues(alpha: filled ? 1 : 0.5),
          width: 1.5,
        ),
      ),
      child: busy
          ? SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(strokeWidth: 2, color: GT.band),
            )
          : Text(
              label,
              style: T
                  .button(color: filled ? GT.band : GT.bandInk)
                  .copyWith(fontSize: 17),
            ),
    ),
  );
}
