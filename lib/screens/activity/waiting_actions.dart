import 'package:flutter/material.dart';

import '../../data/api.dart';
import '../../data/models.dart';
import '../../data/store.dart';
import '../../ui/activity_label.dart';
import '../../ui/toast.dart';
import '../../ui/widgets.dart';
import '../agents/permission_sheet.dart';

/// What an agent's waiting attempt is still waiting on, if it still is: the
/// permission it asked for (by agent) or the site it asked to use (by site).
/// Null once it's been answered or has run out.
Object? openAsk(AuditLog l) {
  if (!isWaiting(l)) return null;
  final s = Store.instance;
  if (l.reason == 'awaiting_permission') {
    return s.notices.permissions
        .where((p) => p.agent.id == l.agentId)
        .firstOrNull;
  }
  final domain = l.partnerDomain;
  if (domain == null) return null;
  return s.sites?.pending.where((p) => p.site.domain == domain).firstOrNull;
}

/// The answer buttons under a waiting attempt, the same as on the ring screen:
/// Not now and Renew (Set up, if it never had a permission) for a permission,
/// Decline and Allow for a site.
class WaitingActions extends StatefulWidget {
  const WaitingActions({
    super.key,
    required this.ask,
    this.padding = const EdgeInsets.fromLTRB(62, 0, 16, 12),
  });
  final Object ask;
  final EdgeInsets padding;
  @override
  State<WaitingActions> createState() => _WaitingActionsState();
}

class _WaitingActionsState extends State<WaitingActions> {
  bool _busy = false;

  Future<void> _do(Future<void> Function() fn, String done) async {
    setState(() => _busy = true);
    try {
      await fn();
      Toast.show(done);
    } on ApiError catch (e) {
      Toast.show(e.forPeople, error: true);
    } finally {
      await Future.wait([
        Store.instance.refreshDashboard(),
        Store.instance.refreshActivity(),
      ]);
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _renew(PermissionAsk ask) async {
    await PermissionSheet.show(context, ask.agent, existing: ask.grant);
    await Future.wait([
      Store.instance.refreshDashboard(),
      Store.instance.refreshActivity(),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final ask = widget.ask;
    final (
      String no,
      VoidCallback onNo,
      String yes,
      VoidCallback onYes,
    ) = switch (ask) {
      PermissionAsk a => (
        'Not now',
        () => _do(
          () => Api.instance.post('/me/permission-requests/${a.id}/decline'),
          'Declined',
        ),
        a.grant == null ? 'Set up' : 'Renew',
        () => _renew(a),
      ),
      SiteRow r => (
        'Decline',
        () => _do(
          () => Api.instance.post('/me/sites/${r.id}/decline'),
          '${r.site.name} declined',
        ),
        'Allow',
        () => _do(
          () => Api.instance.post('/me/sites/${r.id}/allow'),
          '${r.site.name} allowed',
        ),
      ),
      _ => throw ArgumentError('not an ask'),
    };
    return Padding(
      padding: widget.padding,
      child: Row(
        children: [
          Expanded(
            child: Button(
              no,
              // Refusing reads red, answering reads in the app's own colour.
              kind: ButtonKind.danger,
              expand: true,
              small: true,
              onTap: _busy ? null : onNo,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Button(
              yes,
              kind: ButtonKind.primary,
              expand: true,
              small: true,
              busy: _busy,
              onTap: _busy ? null : onYes,
            ),
          ),
        ],
      ),
    );
  }
}
