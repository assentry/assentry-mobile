import 'package:flutter/material.dart';

import '../../core/theme.dart';
import '../../data/auth.dart';
import '../../data/store.dart';
import '../../ui/format.dart';
import '../../ui/nav.dart';
import '../../ui/template/app_page.dart';
import '../../ui/widgets.dart';
import '../../ui/scroll_to_top.dart';

/// The website's Overview: welcome, the three numbers, and the latest five actions.
/// On the phone the "Needs you" card leads, since that is what people open the app for.
class OverviewScreen extends StatefulWidget {
  const OverviewScreen({super.key});
  @override
  State<OverviewScreen> createState() => _OverviewScreenState();
}

class _OverviewScreenState extends State<OverviewScreen> with ScrollToTop {
  @override
  int get tabIndex => Nav.overview;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([Store.instance, Auth.instance]),
      builder: (context, _) {
        final s = Store.instance;
        final name = Auth.instance.person?.name;
        final loading = s.agents == null || s.grants == null || s.logs == null;
        final logs = s.logs ?? const [];
        return AppPage(
          title: (name?.isNotEmpty ?? false) ? 'Welcome back, ${name!.split(' ').first}' : 'Welcome back',
          subtitle: "What your agents are authorised to do",
          controller: scroll,
          onRefresh: s.refreshAll,
          lead: const _NeedsYou(),
          slivers: [
            Box(Padding(
              padding: const EdgeInsets.fromLTRB(GT.margin, GT.gap, GT.margin, 0),
              child: Row(
                children: [
                  _Stat(
                    value: loading ? null : s.activeAgents.length,
                    label: 'Connected agents',
                    hint: '${(s.agents ?? const []).length} total',
                    onTap: () => Nav.goTab(Nav.agents),
                  ),
                  const SizedBox(width: 10),
                  _Stat(
                    value: loading ? null : s.activeGrants.length,
                    label: 'Active permissions',
                    hint: '${(s.grants ?? const []).length} issued all-time',
                    onTap: () => Nav.goTab(Nav.agents),
                  ),
                  const SizedBox(width: 10),
                  _Stat(
                    value: loading ? null : logs.length,
                    label: 'Actions logged',
                    hint: 'verify, disclose, revoke',
                    onTap: () {
                      Nav.activityTab.value = 1;
                      Nav.goTab(Nav.activity);
                    },
                  ),
                ],
              ),
            )),
            if (loading)
              const Box(Skeleton(rows: 4))
            else
              Box(CardGroup(
                title: 'Recent activity',
                children: [
                  if (logs.isEmpty)
                    const EmptyLine(
                        "Nothing's happened yet. Connect an agent, then open it under Agents to grant it permission.")
                  else ...[
                    for (final log in logs.take(5))
                      RowTile(
                        title: log.action,
                        subtitle: '${when(log.createdAt)}${log.partnerName != null ? ' · ${log.partnerName}' : ''}',
                        trailing: StatusChip(log.result, tone: log.result == 'allowed' ? Tone.success : Tone.danger),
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
              )),
          ],
        );
      },
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.value, required this.label, required this.hint, required this.onTap});
  final int? value;
  final String label;
  final String hint;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Expanded(
        child: Pressable(
          semantics: '$label: ${value ?? ''}',
          onTap: onTap,
          child: CardBox(
            padding: const EdgeInsets.fromLTRB(12, 14, 12, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(value == null ? '-' : '$value', style: T.display()),
                const SizedBox(height: 6),
                Text(label, maxLines: 2, style: T.secondary(weight: FontWeight.w600, color: GT.ink)),
                const SizedBox(height: 2),
                Text(hint, maxLines: 2, style: T.secondary(color: GT.ink3).copyWith(fontSize: 12)),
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
              icon: Icons.login_rounded,
              text: n.sites == 1 ? '1 site is waiting for you' : '${n.sites} sites are waiting for you',
              onTap: () {
                Nav.activityTab.value = 0;
                Nav.goTab(Nav.activity);
              },
            ),
          if (n.count > 0)
            _NeedRow(
              icon: Icons.person_outline_rounded,
              text: n.count == 1 ? '1 detail needs your attention' : '${n.count} details need your attention',
              onTap: () => Nav.goTab(Nav.profile),
            ),
        ];
        return CardBox(
          padding: EdgeInsets.zero,
          border: rows.isEmpty ? null : GT.warn,
          child: rows.isEmpty
              ? SizedBox(
                  height: 64,
                  child: Row(children: [
                    const SizedBox(width: 16),
                    Icon(Icons.check_circle_rounded, color: GT.success),
                    const SizedBox(width: 10),
                    Expanded(child: Text('All set. Nothing needs you right now.', style: T.body(weight: FontWeight.w500))),
                  ]),
                )
              : Column(children: [
                  for (var i = 0; i < rows.length; i++) ...[
                    if (i > 0) Divider(height: 1, indent: 16, color: GT.rule),
                    rows[i],
                  ],
                ]),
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
          child: Row(children: [
            const SizedBox(width: 16),
            Icon(icon, color: GT.warn),
            const SizedBox(width: 10),
            Expanded(child: Text(text, style: T.body(weight: FontWeight.w600))),
            Icon(Icons.chevron_right_rounded, color: GT.ink3),
            const SizedBox(width: 10),
          ]),
        ),
      );
}
