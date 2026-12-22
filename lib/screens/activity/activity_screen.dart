import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/haptics.dart';
import '../../core/theme.dart';
import '../../data/api.dart';
import '../../data/models.dart';
import '../../data/settings.dart';
import '../../data/store.dart';
import '../../ui/activity_label.dart';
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
        CardGroup(
          title: "Sites you've allowed",
          children: [
            for (final g in list) _SiteRow(key: ValueKey(g.site.key), group: g),
          ],
        ),
      ),
    ];
  }

  // ---- Other activity ----

  List<Widget> _other() {
    final logs = Store.instance.logs;
    if (logs == null) return const [Box(Skeleton(rows: 5))];
    if (logs.isEmpty) {
      return const [
        Box(CardGroup(children: [EmptyLine('No activity recorded yet.')])),
      ];
    }
    final byDay = <String, List<AuditLog>>{};
    for (final l in logs) {
      byDay.putIfAbsent(_dayHeading(l.createdAt), () => []).add(l);
    }
    return [
      for (final e in byDay.entries)
        Box(
          CardGroup(
            title: e.key,
            children: [for (final l in e.value) _LogRow(log: l)],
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

/// One logged action: an icon tinted by its result, what happened, and when and where.
/// One thing that happened. Tap to open it in place and see the rest of what was
/// recorded, as a site's row on Sign-ins does.
class _LogRow extends StatefulWidget {
  const _LogRow({required this.log});
  final AuditLog log;
  @override
  State<_LogRow> createState() => _LogRowState();
}

class _LogRowState extends State<_LogRow> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final l = widget.log;
    final ok = l.result == 'allowed';
    final tint = ok ? GT.success : GT.danger;
    final reduce = Settings.instance.reduceMotion;
    final summary = [
      if (l.agentName != null) l.agentName!,
      if (l.partnerName != null) l.partnerName!,
      if (!ok) 'denied',
    ].join(' · ').ifEmpty('Assentry');
    return Column(
      children: [
        Pressable(
          semantics: '${activityLabel(l.action)}, $summary',
          onTap: () => setState(() => _open = !_open),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: tint.withValues(alpha: 0.12),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(activityIcon(l.action), size: 18, color: tint),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(activityLabel(l.action), style: T.rowTitle()),
                      const SizedBox(height: 2),
                      Text(summary, style: T.secondary()),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  DateFormat.jm().format(l.createdAt),
                  style: T.secondary(color: GT.ink3).copyWith(fontSize: 12.5),
                ),
                const SizedBox(width: 2),
                AnimatedRotation(
                  turns: _open ? 0.5 : 0,
                  duration: Duration(milliseconds: reduce ? 0 : 200),
                  child: Icon(Icons.expand_more_rounded, color: GT.ink3),
                ),
              ],
            ),
          ),
        ),
        AnimatedSize(
          duration: Duration(milliseconds: reduce ? 0 : 220),
          curve: Curves.easeOut,
          alignment: Alignment.topCenter,
          child: !_open
              ? const SizedBox(width: double.infinity)
              : Padding(
                  padding: const EdgeInsets.fromLTRB(62, 0, 16, 14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (final (k, v) in logDetails(
                        l,
                        Store.instance.profile?.labelFor,
                      ))
                        Padding(
                          padding: const EdgeInsets.only(bottom: 6),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              SizedBox(
                                width: 92,
                                child: Text(
                                  k,
                                  style: T.secondary(color: GT.ink3),
                                ),
                              ),
                              Expanded(
                                child: Text(
                                  v,
                                  style: T.secondary(color: GT.ink),
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
        ),
      ],
    );
  }
}

/// The rest of what was recorded for one entry, as (name, value) lines; only the ones it has.
List<(String, String)> logDetails(
  AuditLog l,
  String Function(String key)? labelFor,
) {
  final m = l.metadata;
  String label(Object? k) => labelFor?.call('$k') ?? '$k';
  List<String> keys(Object? v) =>
      v is List ? [for (final k in v) label(k)] : const [];
  final asked = keys(m['requestedFields']);
  final shared = keys(m['disclosedFields']);
  final missing = keys(m['missing']);
  final expires =
      l.grantExpiresAt ?? DateTime.tryParse('${m['expiresAt'] ?? ''}');
  final reason = l.reason;
  return [
    ('When', when(l.createdAt)),
    ('Result', l.result == 'allowed' ? 'Allowed' : 'Denied'),
    if (reason != null && reason != 'ok' && reason != 'user_requested')
      ('Why', reason.replaceAll('_', ' ')),
    if (reason == 'user_requested') ('By', 'You'),
    if (l.agentName != null) ('Agent', l.agentName!),
    if (l.partnerName != null || l.partnerDomain != null)
      (
        'Site',
        [
          ?l.partnerName,
          if (l.partnerDomain != null && l.partnerDomain != l.partnerName)
            l.partnerDomain!,
        ].join(' · '),
      )
    else if (m['site'] is String)
      ('Site', m['site'] as String),
    if (asked.isNotEmpty) ('Asked for', asked.join(', ')),
    if (shared.isNotEmpty) ('Shared', shared.join(', ')),
    if (missing.isNotEmpty) ('Missing', missing.join(', ')),
    if (m['key'] != null) ('Detail', label(m['key'])),
    if (m['detail'] != null) ('Detail', label(m['detail'])),
    if (m['filename'] != null)
      (
        'File',
        [
          '${m['filename']}',
          if (m['size'] is num) formatSize((m['size'] as num).toInt()),
        ].join(' · '),
      ),
    if (m['summary'] is String) ('Message', m['summary'] as String),
    if (m['deviceName'] is String) ('Device', m['deviceName'] as String),
    if (expires != null)
      (
        expires.isBefore(DateTime.now()) ? 'Expired' : 'Expires',
        when(expires.toLocal()),
      ),
  ];
}

extension on String {
  String ifEmpty(String other) => isEmpty ? other : this;
}

/// One site: a letter tile, its name and how many sign-ins are active. Tap to see them,
/// end one, or remove the site.
class _SiteRow extends StatefulWidget {
  const _SiteRow({super.key, required this.group});
  final _Group group;
  @override
  State<_SiteRow> createState() => _SiteRowState();
}

class _SiteRowState extends State<_SiteRow> {
  bool _open = false;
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
    final active = g.signIns.where((s) => s.active).length;
    final last = g.signIns.isEmpty
        ? null
        : g.signIns
              .map((s) => s.signedInAt)
              .reduce((a, b) => a.isAfter(b) ? a : b);
    final summary = [
      if (g.allowed == null)
        "removed, you'll be asked again"
      else if (g.signIns.isEmpty)
        'no sign-ins yet'
      else
        '${g.signIns.length} sign-in${g.signIns.length == 1 ? '' : 's'}',
      if (last != null) 'last ${ago(last)}',
    ].join(' · ');
    final letter = g.site.name.isEmpty
        ? '?'
        : g.site.name.characters.first.toUpperCase();
    final reduce = Settings.instance.reduceMotion;
    return Column(
      children: [
        Pressable(
          semantics: '${g.site.name}, $summary',
          onTap: () => setState(() => _open = !_open),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: GT.brandTint,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(letter, style: T.heading(color: GT.brand)),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        g.site.name,
                        style: T.rowTitle(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        summary,
                        style: T.secondary(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                if (active > 0) ...[
                  const SizedBox(width: 8),
                  StatusChip('$active active', tone: Tone.success),
                ],
                const SizedBox(width: 4),
                AnimatedRotation(
                  turns: _open ? 0.5 : 0,
                  duration: Duration(milliseconds: reduce ? 0 : 200),
                  child: Icon(Icons.expand_more_rounded, color: GT.ink3),
                ),
              ],
            ),
          ),
        ),
        AnimatedSize(
          duration: Duration(milliseconds: reduce ? 0 : 220),
          curve: Curves.easeOut,
          alignment: Alignment.topCenter,
          child: !_open
              ? const SizedBox(width: double.infinity)
              : Padding(
                  padding: const EdgeInsets.fromLTRB(68, 0, 12, 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (g.site.domain != null)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Text(
                            [
                              g.site.domain!,
                              if (g.allowed?.allowedAt != null)
                                'allowed ${when(g.allowed!.allowedAt!)}',
                            ].join(' · '),
                            style: T
                                .secondary(color: GT.ink3)
                                .copyWith(fontSize: 12.5),
                          ),
                        ),
                      for (final si in g.signIns)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 6),
                          child: Row(
                            children: [
                              Container(
                                width: 8,
                                height: 8,
                                decoration: BoxDecoration(
                                  color: si.active ? GT.success : GT.rule,
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      when(si.signedInAt),
                                      style: T.body(weight: FontWeight.w500),
                                    ),
                                    Text(
                                      [
                                        si.agent.name,
                                        if (si.endedAt != null)
                                          'ended ${ago(si.endedAt!)}',
                                      ].join(' · '),
                                      style: T.secondary(),
                                    ),
                                  ],
                                ),
                              ),
                              if (si.active)
                                TextButton(
                                  onPressed: _ending == si.id
                                      ? null
                                      : () => _end(si),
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
                      if (g.allowed != null)
                        TextButton.icon(
                          style: TextButton.styleFrom(padding: EdgeInsets.zero),
                          onPressed: _removing ? null : _remove,
                          icon: Icon(
                            Icons.public_off_rounded,
                            size: 18,
                            color: GT.danger,
                          ),
                          label: Text(
                            _removing ? 'Removing…' : 'Remove site',
                            style: T.body(
                              color: GT.danger,
                              weight: FontWeight.w600,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
        ),
      ],
    );
  }
}
