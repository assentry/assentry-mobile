import 'package:flutter/material.dart';

import '../../core/theme.dart';
import '../../data/live.dart';
import '../../data/auth.dart';
import '../../data/store.dart';
import '../../ui/log_row.dart';
import '../../ui/nav.dart';
import '../../ui/template/app_page.dart';
import '../../ui/widgets.dart';
import '../../ui/scroll_to_top.dart';

/// The website's Overview: welcome, the three numbers, and the latest actions (as many as
/// fit on the screen, six at most).
/// On the phone the "Needs you" card leads, since that is what people open the app for.
class OverviewScreen extends StatefulWidget {
  const OverviewScreen({super.key});
  @override
  State<OverviewScreen> createState() => _OverviewScreenState();
}

class _OverviewScreenState extends State<OverviewScreen> with ScrollToTop {
  @override
  int get tabIndex => Nav.overview;

  /// Recent activity never runs past the screen: at most this many rows, fewer when
  /// they wouldn't fit below what's above them.
  static const _maxRecent = 6;
  int _recent = _maxRecent;
  final _firstRow = GlobalKey();

  /// After layout: how many rows fit between the first one and the bottom of the
  /// visible page, leaving room for "See all activity".
  void _fitRecent() {
    final row = _firstRow.currentContext?.findRenderObject() as RenderBox?;
    final view =
        Scrollable.maybeOf(_firstRow.currentContext ?? context)?.context
                .findRenderObject()
            as RenderBox?;
    if (row == null || view == null || !row.hasSize || !view.hasSize) return;
    final scrolled = scroll.hasClients ? scroll.offset : 0.0;
    final top = row.localToGlobal(Offset.zero).dy + scrolled;
    final bottom = view.localToGlobal(Offset.zero).dy + view.size.height;
    final room = bottom - top - row.size.height - GT.gap;
    final fit = (room / row.size.height).floor().clamp(1, _maxRecent);
    if (fit != _recent && mounted) setState(() => _recent = fit);
  }

  @override
  Widget build(BuildContext context) {
    // Measured again whenever the screen changes size (rotating, split screen).
    MediaQuery.sizeOf(context);
    return ListenableBuilder(
      listenable: Listenable.merge([Store.instance, Auth.instance]),
      builder: (context, _) {
        final s = Store.instance;
        final name = Auth.instance.person?.name;
        final loading = s.agents == null || s.grants == null || s.logs == null;
        final logs = s.logs ?? const [];
        WidgetsBinding.instance.addPostFrameCallback((_) => _fitRecent());
        return AppPage(
          title: (name?.isNotEmpty ?? false)
              ? 'Welcome back, ${name!.split(' ').first}'
              : 'Welcome back',
          subtitle: "What your agents are authorised to do",
          controller: scroll,
          onRefresh: s.refreshAll,
          lead: const _NeedsYou(),
          slivers: [
            Box(
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  GT.margin,
                  GT.gap,
                  GT.margin,
                  0,
                ),
                child: CardBox(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  child: IntrinsicHeight(
                    child: Row(
                      children: [
                        _Stat(
                          icon: Icons.smart_toy_outlined,
                          value: loading ? null : s.activeAgents.length,
                          label: 'Connected agents',
                          onTap: () => Nav.goTab(Nav.agents),
                        ),
                        VerticalDivider(width: 1, thickness: 1, color: GT.rule),
                        _Stat(
                          icon: Icons.verified_user_outlined,
                          value: loading ? null : s.activeGrants.length,
                          label: 'Active permissions',
                          onTap: () => Nav.goTab(Nav.agents),
                        ),
                        VerticalDivider(width: 1, thickness: 1, color: GT.rule),
                        _Stat(
                          icon: Icons.timeline_rounded,
                          value: loading ? null : logs.length,
                          label: 'Actions logged',
                          onTap: () {
                            Nav.activityTab.value = 1;
                            Nav.goTab(Nav.activity);
                          },
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            if (loading)
              const Box(Skeleton(rows: 4))
            else
              Box(
                CardGroup(
                  title: 'Recent activity',
                  children: [
                    if (logs.isEmpty)
                      const EmptyLine(
                        "Nothing's happened yet. Connect an agent, then open it under Agents to grant it permission.",
                      )
                    else ...[
                      for (final (i, log) in logs.take(_recent).indexed)
                        LogRow(
                          key: ValueKey(log.id),
                          log: log,
                          headerKey: i == 0 ? _firstRow : null,
                        ),
                      RowTile(
                        title: 'See all activity',
                        titleColor: GT.brand,
                        onTap: () {
                          Nav.activityTab.value = 1;
                          Nav.goTab(Nav.activity);
                        },
                      ),
                    ],
                  ],
                ),
              ),
          ],
        );
      },
    );
  }
}

/// One number in the stats card: a small tinted icon, the number, and its label.
class _Stat extends StatelessWidget {
  const _Stat({
    required this.icon,
    required this.value,
    required this.label,
    required this.onTap,
  });
  final IconData icon;
  final int? value;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Expanded(
    child: Pressable(
      semantics: '$label: ${value ?? ''}',
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8),
        child: Column(
          children: [
            Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                color: GT.brandTint,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, size: 18, color: GT.brand),
            ),
            const SizedBox(height: 10),
            Text(
              value == null ? '-' : '$value',
              style: T.display().copyWith(fontSize: 26),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              textAlign: TextAlign.center,
              maxLines: 2,
              style: T.secondary().copyWith(fontSize: 12.5, height: 1.25),
            ),
          ],
        ),
      ),
    ),
  );
}

/// What's waiting on the person, each line going straight there.
class _NeedsYou extends StatelessWidget {
  const _NeedsYou();

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Store.instance,
      builder: (context, _) {
        final n = Store.instance.notices;
        final rows = <Widget>[
          if (n.sites > 0)
            _NeedRow(
              icon: Icons.hourglass_top_rounded,
              text: sitesWaitingLine(n.sites),
              onTap: () {
                Nav.activityTab.value = 0;
                Nav.goTab(Nav.activity);
              },
            ),
          if (n.count > 0)
            _NeedRow(
              icon: Icons.person_outline_rounded,
              text: detailsWaitingLine(n.count),
              onTap: () => Nav.goTab(Nav.profile),
            ),
        ];
        return CardBox(
          padding: EdgeInsets.zero,
          border: rows.isEmpty ? null : GT.warn,
          child: rows.isEmpty
              ? SizedBox(
                  height: 64,
                  child: Row(
                    children: [
                      const SizedBox(width: 16),
                      Icon(Icons.check_circle_rounded, color: GT.success),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'All set. Nothing needs you right now.',
                          style: T.body(weight: FontWeight.w500),
                        ),
                      ),
                    ],
                  ),
                )
              : Column(
                  children: [
                    for (var i = 0; i < rows.length; i++) ...[
                      if (i > 0) Divider(height: 1, indent: 16, color: GT.rule),
                      rows[i],
                    ],
                  ],
                ),
        );
      },
    );
  }
}

class _NeedRow extends StatelessWidget {
  const _NeedRow({required this.icon, required this.text, required this.onTap});
  final IconData icon;
  final String text;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Pressable(
    semantics: text,
    onTap: onTap,
    child: SizedBox(
      height: 62,
      child: Row(
        children: [
          const SizedBox(width: 16),
          Icon(icon, color: GT.warn),
          const SizedBox(width: 10),
          Expanded(
            child: Text(text, style: T.body(weight: FontWeight.w600)),
          ),
          Icon(Icons.chevron_right_rounded, color: GT.ink3),
          const SizedBox(width: 10),
        ],
      ),
    ),
  );
}
