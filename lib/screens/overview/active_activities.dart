import 'package:flutter/material.dart';

import '../../core/theme.dart';
import '../../data/api.dart';
import '../../data/models.dart';
import '../../data/settings.dart';
import '../../data/store.dart';
import '../../ui/format.dart';
import '../agents/agents_screen.dart';
import '../../ui/log_row.dart';
import '../../ui/nav.dart';
import '../../ui/sheets.dart';
import '../../ui/toast.dart';
import '../../ui/widgets.dart';

/// The agents' sign-ins that are still active, newest first.
List<SignIn> activeSignIns() =>
    (Store.instance.signIns ?? const <SignIn>[]).where((s) => s.active).toList()
      ..sort((a, b) => b.signedInAt.compareTo(a.signedInAt));

/// The permissions still in force, soonest to expire first.
List<Grant> activePermissions() =>
    [...Store.instance.activeGrants]
      ..sort((a, b) => a.expiresAt.compareTo(b.expiresAt));

/// The Active activities panel: what is live right now. First the latest three active
/// sign-ins (site, how long ago, agent; tapping one opens it in place, with End sign-in),
/// then the active permissions (agent, the details it may use, when it expires; tapping
/// one opens that agent, where it can be revoked). "Signed in" means the agent may still
/// use the site, not that it is using it right now: Assentry doesn't see what happens there.
class ActiveActivities extends StatelessWidget {
  const ActiveActivities({super.key});

  /// Active activities shows the latest three.
  static const shown = 3;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    // Redraws when the sign-ins change, e.g. one is ended: this panel is built as a
    // constant, so the page around it redrawing isn't enough.
    listenable: Store.instance,
    builder: (context, _) => _build(),
  );

  Widget _build() {
    final active = activeSignIns();
    final permissions = activePermissions();
    // Named on the line above the panels, so the card carries no title, and
    // the room above it stands above that name instead.
    return CardGroup(
      gap: 0,
      children: [
        if (active.isEmpty && permissions.isEmpty)
          const EmptyLine(
            'Nothing active right now. Sign-ins and permissions your agents hold show here.',
          ),
        for (final si in active.take(shown))
          ActiveSignInRow(key: ValueKey(si.id), signIn: si),
        if (active.length > shown)
          RowTile(
            title: 'See all ${active.length} sign-ins',
            titleColor: GT.brand,
            onTap: () {
              Nav.activityTab.value = 0;
              Nav.goTab(Nav.activity);
            },
          ),
        for (final g in permissions.take(shown))
          ActivePermissionRow(key: ValueKey(g.id), grant: g),
        if (permissions.length > shown)
          RowTile(
            title: 'See all ${permissions.length} permissions',
            titleColor: GT.brand,
            onTap: () => Nav.goTab(Nav.agents),
          ),
      ],
    );
  }
}

/// One active sign-in: the site's letter with a live dot, the site, the agent and when.
class ActiveSignInRow extends StatefulWidget {
  const ActiveSignInRow({super.key, required this.signIn});
  final SignIn signIn;
  @override
  State<ActiveSignInRow> createState() => _ActiveSignInRowState();
}

class _ActiveSignInRowState extends State<ActiveSignInRow> {
  bool _open = false;
  bool _ending = false;

  Future<void> _end() async {
    final si = widget.signIn;
    final ok = await confirmAction(
      context,
      title: 'End sign-in?',
      body: '${si.agent.name} is signed out of ${si.site.name} straight away.',
      action: 'End sign-in',
    );
    if (!ok || !mounted) return;
    setState(() => _ending = true);
    try {
      await Api.instance.post('/me/sign-ins/${widget.signIn.id}/end');
      await Store.instance.refreshActivity();
      Toast.show('Sign-in ended');
    } on ApiError catch (e) {
      Toast.show(e.message, error: true);
    } finally {
      if (mounted) setState(() => _ending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final si = widget.signIn;
    final letter = si.site.name.isEmpty
        ? '?'
        : si.site.name.characters.first.toUpperCase();
    // The time first, so it survives when a long agent name is cut short; the label says "signed in".
    final line = '${ago(si.signedInAt)} · ${si.agent.name}';
    final reduce = Settings.instance.reduceMotion;
    return Column(
      children: [
        Pressable(
          semantics: '${si.site.name}, $line',
          onTap: () => setState(() => _open = !_open),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
            child: Row(
              children: [
                // The site's letter, with a green dot: still signed in.
                SizedBox(
                  width: 40,
                  height: 40,
                  child: Stack(
                    clipBehavior: Clip.none,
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
                      Positioned(
                        right: -2,
                        bottom: -2,
                        child: Container(
                          width: 12,
                          height: 12,
                          decoration: BoxDecoration(
                            color: GT.success,
                            shape: BoxShape.circle,
                            border: Border.all(color: GT.card, width: 2),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        si.site.name,
                        style: T.rowTitle(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        line,
                        style: T.secondary(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                const StatusChip('signed in', tone: Tone.success),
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
                  padding: const EdgeInsets.fromLTRB(68, 0, 16, 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (si.site.domain != null)
                        DetailLine('Site', si.site.domain!),
                      DetailLine('Agent', si.agent.name),
                      DetailLine('Signed in', when(si.signedInAt)),
                      const SizedBox(height: 4),
                      // Flush with the lines above: no button padding pushing it in or down.
                      TextButton.icon(
                        style: TextButton.styleFrom(
                          padding: EdgeInsets.zero,
                          minimumSize: const Size(0, 36),
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          alignment: Alignment.centerLeft,
                        ),
                        onPressed: _ending ? null : _end,
                        icon: Icon(
                          Icons.power_settings_new_rounded,
                          size: 18,
                          color: GT.danger,
                        ),
                        label: Text(
                          _ending ? 'Ending…' : 'End sign-in',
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

/// One active permission: the agent, the details it may use and when it expires.
/// It drops open in place, like a sign-in beside it: the details in full, and a
/// way through to the agent, where it can be revoked. It never opens a page by
/// itself.
class ActivePermissionRow extends StatefulWidget {
  const ActivePermissionRow({super.key, required this.grant});
  final Grant grant;
  @override
  State<ActivePermissionRow> createState() => _ActivePermissionRowState();
}

class _ActivePermissionRowState extends State<ActivePermissionRow> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final g = widget.grant;
    final agent = (Store.instance.agents ?? const <Agent>[])
        .where((a) => a.id == g.agentId)
        .firstOrNull;
    final fields = g.consentedFields.map(Store.instance.labelOf).join(', ');
    final name = agent?.name ?? 'An agent';
    final line =
        '${fields.isEmpty ? 'No details' : fields} · until ${when(g.expiresAt)}';
    final reduce = Settings.instance.reduceMotion;
    return Column(
      children: [
        Pressable(
          semantics: '$name, $line',
          onTap: () => setState(() => _open = !_open),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: GT.success.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    Icons.verified_user_outlined,
                    size: 20,
                    color: GT.success,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        name,
                        style: T.rowTitle(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        line,
                        style: T.secondary(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                const StatusChip('permitted', tone: Tone.success),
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
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                  // The permission itself, the same row as on Agents: its menu
                  // (update, revoke, renew) and, a tap further, its history and
                  // the details it grants. Everything is here, so there is no
                  // agent page to go to.
                  child: agent == null
                      ? const EmptyLine('This agent is no longer here.')
                      : PermissionRow(
                          key: ValueKey(g.id),
                          grant: g,
                          agent: agent,
                          indent: 0,
                        ),
                ),
        ),
      ],
    );
  }
}
