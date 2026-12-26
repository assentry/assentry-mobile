import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/haptics.dart';
import '../../core/theme.dart';
import '../../data/api.dart';
import '../../data/models.dart';
import '../../data/settings.dart';
import '../../data/store.dart';
import '../../ui/format.dart';
import '../../ui/log_row.dart';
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

class _ActivityScreenState extends State<ActivityScreen>
    with ScrollToTop, SingleTickerProviderStateMixin {
  @override
  int get tabIndex => Nav.activity;

  /// Switching between Sign-ins and Other activity used to swap the page's
  /// contents on the spot, which read as a jump. The new view fades in instead.
  late final AnimationController _fade = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 240),
    value: 1,
  );
  late final Animation<double> _fadeIn = CurvedAnimation(
    parent: _fade,
    curve: Curves.easeOut,
  );

  @override
  void initState() {
    super.initState();
    Nav.activityTab.addListener(_onView);
  }

  void _onView() {
    if (Settings.instance.reduceMotion) {
      _fade.value = 1;
      return;
    }
    _fade.forward(from: 0);
  }

  @override
  void dispose() {
    Nav.activityTab.removeListener(_onView);
    _fade.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([Store.instance, Nav.activityTab]),
      builder: (context, _) {
        final s = Store.instance;
        final view = Nav.activityTab.value;
        // Swiping sideways anywhere on the page switches between the two views,
        // as tapping them does: left for Other activity, right for Sign-ins.
        void swipe(DragEndDetails d) {
          final v = d.primaryVelocity ?? 0;
          final next = v < -150 ? 1 : (v > 150 ? 0 : view);
          if (next == view) return;
          Haptics.select();
          Nav.activityTab.value = next;
        }

        return GestureDetector(
          behavior: HitTestBehavior.translucent,
          onHorizontalDragEnd: swipe,
          child: AppPage(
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
            slivers: [
              SliverFadeTransition(
                opacity: _fadeIn,
                sliver: SliverMainAxisGroup(
                  slivers: view == 0 ? _signIns(context) : _other(),
                ),
              ),
            ],
          ),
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
            children: [for (final l in e.value) LogRow(log: l)],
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
            '${p.agent?.phrase ?? 'Your agent'} wants to sign in to ${p.site.name}',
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
                  // Refusing reads red, answering in the app's own colour, as
                  // on every other ask.
                  kind: ButtonKind.danger,
                  expand: true,
                  onTap: _busy ? null : () => _decide('decline'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Button(
                  'Allow',
                  kind: ButtonKind.primary,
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
    final ok = await confirmAction(
      context,
      title: 'End sign-in?',
      body: '${si.agent.name} is signed out of ${si.site.name} straight away.',
      action: 'End sign-in',
    );
    if (!ok || !mounted) return;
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
                                        // The label at the end of the line says
                                        // it ended, so the line only says when.
                                        if (si.endedAt != null)
                                          ago(si.endedAt!),
                                      ].join(' · '),
                                      style: T.secondary(),
                                    ),
                                  ],
                                ),
                              ),
                              // Each sign-in says where it stands, as the
                              // entries on Other activity do.
                              StatusChip(
                                si.active ? 'signed in' : 'ended',
                                tone: si.active ? Tone.success : Tone.danger,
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
