import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/haptics.dart';
import '../../core/theme.dart';
import '../../data/api.dart';
import '../../data/models.dart';
import '../../data/store.dart';
import '../../ui/format.dart';
import '../../ui/nav.dart';
import '../../ui/scroll_to_top.dart';
import '../../ui/sheets.dart';
import '../../ui/template/app_page.dart';
import '../../ui/toast.dart';
import '../../ui/widgets.dart';

/// The website's Activity: sign-ins on one tab, everything else on the other.
class ActivityScreen extends StatefulWidget {
  const ActivityScreen({super.key});
  @override
  State<ActivityScreen> createState() => _ActivityScreenState();
}

class _ActivityScreenState extends State<ActivityScreen> with ScrollToTop {
  @override
  int get tabIndex => Nav.activity;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([Store.instance, Nav.activityTab]),
      builder: (context, _) {
        final s = Store.instance;
        final view = Nav.activityTab.value;
        return AppPage(
          title: 'Activity',
          subtitle: 'What your agents did',
          controller: scroll,
          onRefresh: () =>
              Future.wait([s.refreshActivity(), s.refreshDashboard()]),
          lead: Segmented<int>(
            onBand: true,
            options: [
              (0, 'Sign-ins', s.notices.sites),
              (1, 'Other activity', null),
            ],
            value: view,
            onChanged: (v) => Nav.activityTab.value = v,
          ),
          slivers: view == 0 ? _signIns(context) : _other(),
        );
      },
    );
  }

  // ---- Sign-ins ----

  List<Widget> _signIns(BuildContext context) {
    final s = Store.instance;
    final sites = s.sites;
    final signIns = s.signIns;
    return [
      if (sites != null && sites.pending.isNotEmpty)
        Box(
          CardGroup(
            title: 'Waiting for you',
            intro: 'The first time your agent signs in to a site, you decide whether that site is allowed. Only allow sites you meant your agent to use.',
            border: GT.warn,
            children: [for (final p in sites.pending) WaitingSite(row: p)],
          ),
        ),
      if (sites == null || signIns == null)
        const Box(Skeleton(rows: 3))
      else
        ..._allowed(context, sites, signIns),
    ];
  }

  List<Widget> _allowed(
    BuildContext context,
    Sites sites,
    List<SignIn> signIns,
  ) {
    // One entry per site: the site you allowed, with the sign-ins made to it.
    final groups = <String, _Group>{};
    for (final a in sites.allowed) {
      groups[a.site.key] = _Group(a.site, a);
    }
    for (final si in signIns) {
      groups
          .putIfAbsent(si.site.key, () => _Group(si.site, null))
          .signIns
          .add(si);
    }
    final list = groups.values.toList()
      ..sort((a, b) => b.latest.compareTo(a.latest));
    if (list.isEmpty) {
      return [
        const Box(
          CardGroup(
            title: "Sites you've allowed",
            children: [
              EmptyLine(
                'No sites yet. When you allow a site your agent wants to sign in to, it shows up here.',
              ),
            ],
          ),
        ),
      ];
    }
    return [
      Box(
        Padding(
          padding: const EdgeInsets.fromLTRB(22, GT.gap, 22, 0),
          child: Text("SITES YOU'VE ALLOWED", style: T.label()),
        ),
      ),
      for (final g in list) Box(_SiteCard(group: g)),
    ];
  }

  // ---- Other activity ----

  List<Widget> _other() {
    final logs = Store.instance.logs;
    if (logs == null) return const [Box(Skeleton(rows: 5))];
    final intro = const Box(
      Hint(
        'Everything else your agents and you did: permissions, sharing and more.',
        padding: EdgeInsets.fromLTRB(22, 16, 22, 0),
      ),
    );
    if (logs.isEmpty) {
      return [
        intro,
        const Box(
          CardGroup(children: [EmptyLine('No activity recorded yet.')]),
        ),
      ];
    }
    final byDay = <String, List<AuditLog>>{};
    for (final l in logs) {
      byDay.putIfAbsent(_dayHeading(l.createdAt), () => []).add(l);
    }
    return [
      intro,
      for (final e in byDay.entries)
        Box(
          CardGroup(
            title: e.key,
            children: [
              for (final l in e.value)
                RowTile(
                  title: l.action,
                  subtitle: [
                    DateFormat.jm().format(l.createdAt),
                    if (l.partnerName != null) l.partnerName!,
                  ].join(' · '),
                  detail: l.reason,
                  trailing: StatusChip(
                    l.result,
                    tone: l.result == 'allowed' ? Tone.success : Tone.danger,
                  ),
                ),
            ],
          ),
        ),
    ];
  }

  static String _dayHeading(DateTime d) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final that = DateTime(d.year, d.month, d.day);
    final diff = today.difference(that).inDays;
    if (diff == 0) return 'Today';
    if (diff == 1) return 'Yesterday';
    return DateFormat.yMMMMd().format(d);
  }
}

class _Group {
  _Group(this.site, this.allowed);
  final SiteRef site;
  final SiteRow? allowed;
  final List<SignIn> signIns = [];
  DateTime get latest => [
    allowed?.allowedAt ?? DateTime.fromMillisecondsSinceEpoch(0),
    ...signIns.map((s) => s.signedInAt),
  ].reduce((a, b) => a.isAfter(b) ? a : b);
}

/// "{agent} wants to sign in to {site}", with Decline and Allow. Also used by Overview's call screen.
class WaitingSite extends StatefulWidget {
  const WaitingSite({super.key, required this.row});
  final SiteRow row;
  @override
  State<WaitingSite> createState() => _WaitingSiteState();
}

class _WaitingSiteState extends State<WaitingSite> {
  bool _busy = false;

  Future<void> _decide(String action) async {
    setState(() => _busy = true);
    try {
      await Api.instance.post('/me/sites/${widget.row.id}/$action');
      if (action == 'allow') Haptics.press();
      await Future.wait([
        Store.instance.refreshActivity(),
        Store.instance.refreshDashboard(),
      ]);
      Toast.show(
        action == 'allow'
            ? '${widget.row.site.name} allowed'
            : '${widget.row.site.name} declined',
      );
    } on ApiError catch (e) {
      Toast.show(e.message, error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.row;
    final asks = p.asksFor.isEmpty
        ? "It doesn't ask for any of your details."
        : 'It asks for: ${p.asksFor.map((f) => f.label + (f.required ? ' (required)' : '')).join(', ')}. It only gets what you allow.';
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${p.agent?.name ?? 'Your agent'} wants to sign in to ${p.site.name}',
            style: T.rowTitle(),
          ),
          const SizedBox(height: 2),
          Text(
            '${p.site.domain ?? ''} · ${ago(p.requestedAt)}',
            style: T.secondary(),
          ),
          const SizedBox(height: 4),
          Text(asks, style: T.secondary()),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: Button(
                  'Decline',
                  kind: ButtonKind.secondary,
                  expand: true,
                  onTap: _busy ? null : () => _decide('decline'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Button(
                  'Allow',
                  kind: ButtonKind.success,
                  expand: true,
                  busy: _busy,
                  onTap: () => _decide('allow'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SiteCard extends StatefulWidget {
  const _SiteCard({required this.group});
  final _Group group;
  @override
  State<_SiteCard> createState() => _SiteCardState();
}

class _SiteCardState extends State<_SiteCard> {
  String? _ending;
  bool _removing = false;

  Future<void> _remove() async {
    final g = widget.group;
    final ok = await confirmAction(
      context,
      title: 'Remove ${g.site.name}?',
      body: "Your agents are signed out of it and it stops getting your details. You're asked again if an agent goes back.",
      action: 'Remove site',
    );
    if (!ok) return;
    setState(() => _removing = true);
    try {
      await Api.instance.post('/me/sites/${g.allowed!.id}/remove');
      await Store.instance.refreshActivity();
      Toast.show('${g.site.name} removed');
    } on ApiError catch (e) {
      Toast.show(e.message, error: true);
    } finally {
      if (mounted) setState(() => _removing = false);
    }
  }

  Future<void> _end(SignIn si) async {
    setState(() => _ending = si.id);
    try {
      await Api.instance.post('/me/sign-ins/${si.id}/end');
      await Store.instance.refreshActivity();
      Toast.show('Sign-in ended');
    } on ApiError catch (e) {
      Toast.show(e.message, error: true);
    } finally {
      if (mounted) setState(() => _ending = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final g = widget.group;
    final status = g.allowed?.allowedAt != null
        ? 'allowed on ${when(g.allowed!.allowedAt!)}'
        : (g.allowed != null ? '' : "removed, you'll be asked again");
    final second = [
      if (g.site.domain != null) g.site.domain!,
      if (status.isNotEmpty) status,
    ].join(' · ');
    return Padding(
      padding: const EdgeInsets.fromLTRB(GT.margin, 10, GT.margin, 0),
      child: CardBox(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(g.site.name, style: T.heading()),
            if (second.isNotEmpty) ...[
              const SizedBox(height: 2),
              Text(second, style: T.secondary()),
            ],
            const SizedBox(height: 10),
            if (g.signIns.isEmpty)
              Text('No sign-ins yet.', style: T.secondary(color: GT.ink3))
            else
              for (final si in g.signIns)
                Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
                  decoration: BoxDecoration(
                    color: GT.dark ? const Color(0x08FFFFFF) : GT.page,
                    borderRadius: BorderRadius.circular(GT.control),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Signed in on ${when(si.signedInAt)}',
                              style: T.body(weight: FontWeight.w500),
                            ),
                            Text(
                              [
                                si.agent.name,
                                if (si.endedAt != null)
                                  'ended ${when(si.endedAt!)}',
                              ].join(' · '),
                              style: T.secondary(),
                            ),
                          ],
                        ),
                      ),
                      StatusChip(
                        si.active ? 'Active' : 'Ended',
                        tone: si.active ? Tone.success : Tone.neutral,
                      ),
                      if (si.active)
                        TextButton(
                          onPressed: _ending == si.id ? null : () => _end(si),
                          child: Text(
                            _ending == si.id ? 'Ending…' : 'End',
                            style: T.body(
                              color: GT.danger,
                              weight: FontWeight.w600,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
            if (g.allowed != null) ...[
              const SizedBox(height: 4),
              Button(
                _removing ? 'Removing…' : 'Remove site',
                small: true,
                kind: ButtonKind.danger,
                busy: _removing,
                onTap: _remove,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
