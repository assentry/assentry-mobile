import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/config.dart';
import '../../core/haptics.dart';
import '../../core/theme.dart';
import '../../data/api.dart';
import '../../data/models.dart';
import '../../data/store.dart';
import '../../data/settings.dart';
import '../../ui/activity_label.dart';
import '../../ui/log_row.dart' show isDeclined;
import '../../ui/format.dart';
import '../../ui/nav.dart';
import '../../ui/scroll_to_top.dart';
import '../../ui/sheets.dart';
import '../../ui/template/app_page.dart';
import '../../ui/toast.dart';
import '../../ui/swipe_panels.dart';
import '../../ui/brand.dart';
import '../../ui/widgets.dart';
import 'permission_sheet.dart';

/// The website's Agents: the agents list (each drops down to its permissions), with
/// Connect an agent fixed at the bottom.
class AgentsScreen extends StatefulWidget {
  const AgentsScreen({super.key});
  @override
  State<AgentsScreen> createState() => _AgentsScreenState();
}

class _AgentsScreenState extends State<AgentsScreen> with ScrollToTop {
  @override
  int get tabIndex => Nav.agents;

  /// How many details its permission covers: "2 details"; "no permission" without an
  /// active one.
  String _permissionCount(String agentId) {
    final active = agentPermissions(agentId).where((g) => g.active).toList();
    if (active.isEmpty) return 'no permission';
    final n = {for (final g in active) ...g.consentedFields}.length;
    return detailCount(n);
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Store.instance,
      builder: (context, _) {
        final agents = Store.instance.agents;
        return AppPage(
          title: 'Your agents',
          subtitle: 'The AIs that act for you',
          controller: scroll,
          onRefresh: Store.instance.refreshDashboard,
          // The one action stays in reach at the bottom, above the tabs, however long the list.
          bottomBar: Button(
            'Connect an agent',
            icon: Icons.add_link_rounded,
            expand: true,
            onTap: () => ConnectSheet.show(context),
          ),
          slivers: [
            if (agents == null)
              const Box(Skeleton(rows: 3))
            else if (agents.isEmpty)
              const Box(
                CardGroup(children: [EmptyLine('No agents connected yet.')]),
              )
            else
              // A card each. An agent is its own thing, with its own permission
              // and its own history, and sharing one card made them read as
              // rows of a single list instead. The page title already says what
              // they are, and each opens in place to what it can do.
              for (final a in agents)
                Box(
                  CardGroup(
                    children: [
                      _AgentRow(
                        key: ValueKey(a.id),
                        agent: a,
                        summary: _permissionCount(a.id),
                      ),
                    ],
                  ),
                ),
          ],
        );
      },
    );
  }
}

/// One agent. Tapping it drops down in place to its one permission (tap that to update
/// it and see its history), or "Set up a permission", then Revoke agent (Delete agent
/// once it's revoked). No second permission is ever made from here.
class _AgentRow extends StatefulWidget {
  const _AgentRow({super.key, required this.agent, required this.summary});
  final Agent agent;
  final String summary;
  @override
  State<_AgentRow> createState() => _AgentRowState();
}

class _AgentRowState extends State<_AgentRow> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final a = widget.agent;
    final reduce = Settings.instance.reduceMotion;
    final held = agentPermissions(a.id);
    return Column(
      children: [
        Pressable(
          semantics: '${a.name}, ${a.active ? widget.summary : 'revoked'}',
          onTap: () => setState(() => _open = !_open),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
            child: Row(
              children: [
                AgentTile(platform: a.platform, faded: !a.active),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // The chip and the chevron ride on the name's own line, so
                      // the label reads as the agent's and not as part of the line
                      // under it. The name and its buttons keep the room they need.
                      Row(
                        children: [
                          Expanded(
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Flexible(
                                  child: Text(
                                    a.name,
                                    style: T.rowTitle(
                                      color: a.active ? null : GT.ink2,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                // Right by the agent's name: revoke while it's active,
                                // reactivate once it's revoked. Both ask first.
                                IconButton(
                                  tooltip: a.active
                                      ? 'Revoke agent'
                                      : 'Reactivate agent',
                                  padding: EdgeInsets.zero,
                                  visualDensity: VisualDensity.compact,
                                  constraints: const BoxConstraints(
                                    minWidth: 36,
                                    minHeight: 28,
                                  ),
                                  icon: Icon(
                                    a.active
                                        ? Icons.block_rounded
                                        : Icons.restart_alt_rounded,
                                    size: 22,
                                    color: a.active ? GT.danger : GT.success,
                                  ),
                                  onPressed: () => a.active
                                      ? revokeAgent(context, a)
                                      : reactivateAgent(context, a),
                                ),
                                // Once revoked it can be deleted too: a bin just after.
                                if (!a.active)
                                  IconButton(
                                    tooltip: 'Delete agent',
                                    padding: EdgeInsets.zero,
                                    visualDensity: VisualDensity.compact,
                                    constraints: const BoxConstraints(
                                      minWidth: 36,
                                      minHeight: 28,
                                    ),
                                    icon: Icon(
                                      Icons.delete_outline_rounded,
                                      size: 22,
                                      color: GT.danger,
                                    ),
                                    onPressed: () => deleteAgent(context, a),
                                  ),
                              ],
                            ),
                          ),
                          // On the narrowest phones a revoked agent's two icons need
                          // the room, so its chip goes: the faded tile, its subtitle
                          // and the reactivate icon already say it's revoked.
                          if (a.active ||
                              MediaQuery.sizeOf(context).width >= 360) ...[
                            const SizedBox(width: 8),
                            StatusChip(
                              a.active ? 'Active' : 'Revoked',
                              tone: a.active ? Tone.success : Tone.neutral,
                            ),
                          ],
                          const SizedBox(width: 2),
                          AnimatedRotation(
                            turns: _open ? 0.5 : 0,
                            duration: Duration(milliseconds: reduce ? 0 : 200),
                            child: Icon(
                              Icons.expand_more_rounded,
                              color: GT.ink3,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${a.platformLabel} · ${a.active ? widget.summary : 'revoked'}',
                        style: T.secondary(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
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
                  // The buttons use the card's full width; the permissions line up
                  // with the agent's name above.
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Between the agent and its permission: ── Permissions ──.
                      const _Separator('Permissions'),
                      if (held.isEmpty)
                        a.active
                            ? RowTile(
                                leading: Icon(
                                  Icons.add_moderator_outlined,
                                  color: GT.brand,
                                ),
                                title: 'Set up a permission',
                                subtitle: 'Choose what it may share, and for how long',
                                titleColor: GT.brand,
                                onTap: () => PermissionSheet.show(context, a),
                              )
                            : Padding(
                                padding: const EdgeInsets.only(
                                  left: 52,
                                  bottom: 6,
                                ),
                                child: Text(
                                  'Revoked: it holds no permission.',
                                  style: T.secondary(color: GT.ink3),
                                ),
                              ),
                      for (final g in held)
                        PermissionRow(key: ValueKey(g.id), grant: g, agent: a),
                      const SizedBox(height: 8),
                    ],
                  ),
                ),
        ),
      ],
    );
  }
}

/// A thin line either side of a small label, across the card: ── Permissions ──.
class _Separator extends StatelessWidget {
  const _Separator(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 2, bottom: 8),
    child: Row(
      children: [
        Expanded(child: Divider(height: 1, color: GT.rule)),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: Text(
            text,
            style: T.secondary(color: GT.ink3).copyWith(fontSize: 12.5),
          ),
        ),
        Expanded(child: Divider(height: 1, color: GT.rule)),
      ],
    ),
  );
}

/// "1 detail", "3 details", "no details" (or "No details" to start a line).
String detailCount(int n, {bool capital = false}) => n == 0
    ? (capital ? 'No details' : 'no details')
    : (n == 1 ? '1 detail' : '$n details');

/// The permission an agent has, one per agent: the active one (more than one only for
/// permissions made before this rule), or else the one that ended last. None at all
/// means it never had one.
List<Grant> agentPermissions(String agentId) {
  final own = (Store.instance.grants ?? const <Grant>[])
      .where((g) => g.agentId == agentId)
      .toList();
  final active = own.where((g) => g.active).toList()
    ..sort((x, y) => x.expiresAt.compareTo(y.expiresAt));
  if (active.isNotEmpty) return active;
  if (own.isEmpty) return const [];
  DateTime ended(Grant g) => g.revokedAt ?? g.expiresAt;
  own.sort((x, y) => ended(y).compareTo(ended(x)));
  return [own.first];
}

/// The agent's permission, with a pencil at the end of its line (a menu: Update or Revoke
/// permission; Renew once it has ended). Tapping the line drops down to everything
/// logged against it, newest first.
/// The shield's width and the gap after it, before a permission's label.
const _iconGutter = 28.0;

/// The height of a row's first line. The shield, the chip, the pencil and the
/// chevron all ride in this band, so they stay level with the title instead of
/// drifting towards the line under it.
const _titleLine = 28.0;

class PermissionRow extends StatefulWidget {
  const PermissionRow({
    super.key,
    required this.grant,
    required this.agent,
    this.indent = 52,
  });
  final Grant grant;
  final Agent agent;

  /// Lines it up with the agent's name in the agents list; 0 on the agent page.
  final double indent;
  @override
  State<PermissionRow> createState() => _PermissionRowState();
}

class _PermissionRowState extends State<PermissionRow> {
  bool _open = false;
  Future<List<AuditLog>>? _history;

  /// The history and the granted details each scroll in their own box, so a long
  /// list doesn't move the page.
  final _historyScroll = ScrollController();
  final _grantedScroll = ScrollController();
  final _historyBox = GlobalKey();
  final _grantedBox = GlobalKey();

  /// How tall a list may grow: down to where the page's scrolling area ends (the top
  /// of the Connect an agent button). Measured once it's on screen.
  double _listMax = 240;

  /// The history's height on screen. Granted permission takes the same height, so
  /// the card doesn't shrink when switching; a longer list scrolls inside instead.
  double? _historyHeight;

  void _measure(GlobalKey key) {
    if (!mounted) return;
    final box = key.currentContext?.findRenderObject() as RenderBox?;
    final page =
        Scrollable.maybeOf(context)?.context.findRenderObject() as RenderBox?;
    if (box == null || page == null || !box.attached || !page.attached) return;
    final top = box.localToGlobal(Offset.zero).dy;
    final bottom = page.localToGlobal(Offset(0, page.size.height)).dy;
    final room = (bottom - top - 8).clamp(160.0, double.infinity);
    final height = key == _historyBox ? box.size.height : _historyHeight;
    if ((room - _listMax).abs() > 1 ||
        (height != null && (height - (_historyHeight ?? -10)).abs() > 1)) {
      setState(() {
        _listMax = room;
        _historyHeight = height;
      });
    }
  }

  @override
  void dispose() {
    _historyScroll.dispose();
    _grantedScroll.dispose();
    super.dispose();
  }

  /// Histories already read, so opening one again shows it at once.
  static final _historyCache = <String, List<AuditLog>>{};

  @override
  void initState() {
    super.initState();
    // Read ahead as soon as the agent opens, so the history is ready by the
    // time the permission is tapped: no spinner.
    _load();
  }

  void _load() {
    final id = widget.grant.id;
    // A failed load shows as a line in the history, so it never goes unhandled.
    _history = Api.instance.permissionHistory(id).then((logs) {
      _historyCache[id] = logs;
      return logs;
    })..ignore();
  }

  @override
  void didUpdateWidget(PermissionRow old) {
    super.didUpdateWidget(old);
    // Updated, renewed or revoked: read its history again.
    final g = widget.grant, o = old.grant;
    if (_open &&
        (g.expiresAt != o.expiresAt ||
            g.revokedAt != o.revokedAt ||
            g.consentedFields.join() != o.consentedFields.join())) {
      _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    final g = widget.grant;
    final a = widget.agent;
    final status = g.status;
    final tone = status == 'Active'
        ? Tone.success
        : (status == 'Revoked' ? Tone.danger : Tone.warn);
    final fields = g.consentedFields.map(Store.instance.labelOf).join(', ');
    final reduce = Settings.instance.reduceMotion;
    final line = switch (status) {
      'Active' => 'Until ${when(g.expiresAt)}',
      'Revoked' => 'Revoked ${when(g.revokedAt!)}',
      _ => 'Expired ${when(g.expiresAt)}',
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Pressable(
          semantics:
              'Permission, $status, ${fields.isEmpty ? 'no details' : fields}',
          onTap: () => setState(() {
            _open = !_open;
            // Opening reads it again in the background; what's known shows at once.
            if (_open) _load();
          }),
          child: Padding(
            // The shield sits to the left, so the label itself lines up with the
            // agent's name above (and with the history that opens under it).
            padding: EdgeInsets.fromLTRB(
              widget.indent >= _iconGutter
                  ? widget.indent - _iconGutter
                  : widget.indent,
              6,
              0,
              6,
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  height: _titleLine,
                  child: Center(
                    child: Icon(
                      status == 'Active'
                          ? Icons.verified_user_outlined
                          : Icons.gpp_maybe_outlined,
                      size: 18,
                      color: status == 'Active' ? GT.success : GT.ink3,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(
                        height: _titleLine,
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                'Total permissions: ${g.consentedFields.length}',
                                style: T.secondary(
                                  color: GT.ink,
                                  weight: FontWeight.w600,
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            StatusChip(status.toLowerCase(), tone: tone),
                            // A pencil at the end of the line; its menu holds
                            // what can be done.
                            if (a.active) _EditPermission(grant: g, agent: a),
                            AnimatedRotation(
                              turns: _open ? 0.5 : 0,
                              duration: Duration(
                                milliseconds: reduce ? 0 : 200,
                              ),
                              child: Icon(
                                Icons.expand_more_rounded,
                                color: GT.ink3,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Text(line, style: T.secondary(color: GT.ink3)),
                    ],
                  ),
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
                  padding: EdgeInsets.fromLTRB(widget.indent, 4, 0, 6),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SizedBox(height: 12),
                      // Swiped sideways, or picked by name: what happened to it,
                      // and what it grants.
                      SwipePanels(
                        labels: const ['History', 'Granted permission'],
                        // History on the left edge, Granted permission on the
                        // right edge, the pipe between them. Granted permission
                        // is the longer name, so it takes the wider share.
                        header: panelTabs(
                          const ['History', 'Granted permission'],
                          flex: const [1, 2],
                        ),
                        pages: [
                          _panel(_historyList(g, status)),
                          _panel(_grantedList(g)),
                        ],
                      ),
                    ],
                  ),
                ),
        ),
      ],
    );
  }

  /// A panel's list, filling the card's width (its name is on the tab line above).
  Widget _panel(Widget list) => SizedBox(width: double.infinity, child: list);

  /// Only the list scrolls: a short one takes its own height, a long one grows down
  /// to the Connect an agent button and then scrolls inside.
  Widget _ownScroll(
    GlobalKey key,
    ScrollController scroll,
    List<Widget> rows, {
    double? height,
  }) {
    WidgetsBinding.instance.addPostFrameCallback((_) => _measure(key));
    return ConstrainedBox(
      key: key,
      constraints: height != null
          ? BoxConstraints.tightFor(height: height)
          : BoxConstraints(maxHeight: _listMax),
      // No scroll bar: the list just scrolls.
      child: ScrollConfiguration(
        behavior: ScrollConfiguration.of(context).copyWith(scrollbars: false),
        child: SingleChildScrollView(
          controller: scroll,
          primary: false,
          physics: const ClampingScrollPhysics(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: rows,
          ),
        ),
      ),
    );
  }

  /// The details this permission lets the agent share, by name.
  Widget _grantedList(Grant g) {
    final profile = Store.instance.profile;
    String label(String key) =>
        profile?.labelFor(key) ?? Store.instance.labelOf(key);
    final height = _historyHeight;
    if (g.consentedFields.isEmpty) {
      return SizedBox(
        height: height,
        child: Text(
          'No details: it signs in without sharing any.',
          style: T.secondary(color: GT.ink3),
        ),
      );
    }
    // A mark at the end of each line says at a glance whether it's still shared:
    // a green check while active, an amber timer once expired, a red block once revoked.
    final (IconData mark, Color color, String state) = switch (g.status) {
      'Active' => (Icons.check_circle_rounded, GT.success, 'active'),
      'Revoked' => (Icons.block_rounded, GT.danger, 'revoked'),
      _ => (Icons.timer_off_outlined, GT.warn, 'expired'),
    };
    return _ownScroll(_grantedBox, _grantedScroll, height: height, [
      for (final key in g.consentedFields)
        Semantics(
          label: '${label(key)}, $state',
          excludeSemantics: true,
          child: Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(
              children: [
                Expanded(
                  child: Text(label(key), style: T.secondary(color: GT.ink)),
                ),
                const SizedBox(width: 10),
                Icon(mark, size: 18, color: color),
              ],
            ),
          ),
        ),
    ]);
  }

  Widget _historyList(Grant g, String status) => FutureBuilder<List<AuditLog>>(
    future: _history,
    initialData: _historyCache[g.id],
    builder: (context, snap) {
      // A failed re-read keeps showing what was already read.
      final logs = snap.hasError ? _historyCache[g.id] : snap.data;
      if (snap.hasError && logs == null) {
        return Text(
          "Couldn't load its history. Pull to refresh.",
          style: T.secondary(color: GT.ink3),
        );
      }
      // Still on its way (rare: it's read ahead): the pulsing A.
      if (logs == null) {
        return const Padding(
          padding: EdgeInsets.symmetric(vertical: 6),
          child: ALoader(size: 22),
        );
      }
      return _ownScroll(_historyBox, _historyScroll, [
        // Expiring isn't an action anyone takes, so it isn't
        // logged; it still belongs in the history.
        if (status == 'Expired')
          _HistoryLine(
            icon: Icons.timer_off_outlined,
            title: 'Permission expired',
            detail: when(g.expiresAt),
          ),
        for (final l in logs)
          _HistoryLine(
            icon: logIcon(l),
            title: historyTitle(l),
            detail: historyDetail(l),
            denied: l.result != 'allowed' || isDeclined(l),
          ),
        if (logs.isEmpty && status != 'Expired')
          Text('Nothing logged yet.', style: T.secondary(color: GT.ink3)),
      ]);
    },
  );
}

/// The pencil at the end of the permission's line ("Edit permission"): a menu dropping
/// down under it with Update permission and Revoke permission (Renew permission once it
/// has ended; there's nothing left to revoke).
class _EditPermission extends StatelessWidget {
  const _EditPermission({required this.grant, required this.agent});
  final Grant grant;
  final Agent agent;

  @override
  Widget build(BuildContext context) {
    final g = grant;
    Widget item(
      String label,
      IconData icon,
      VoidCallback onTap, {
      bool danger = false,
    }) => MenuItemButton(
      leadingIcon: Icon(icon, size: 20, color: danger ? GT.danger : GT.ink),
      onPressed: onTap,
      child: Text(
        label,
        style: T.body(
          color: danger ? GT.danger : GT.ink,
          weight: FontWeight.w600,
        ),
      ),
    );
    return MenuAnchor(
      alignmentOffset: const Offset(0, 6),
      style: MenuStyle(
        backgroundColor: WidgetStatePropertyAll(
          GT.dark ? const Color(0xFF1A1A1A) : GT.card,
        ),
        surfaceTintColor: const WidgetStatePropertyAll(Colors.transparent),
        shape: WidgetStatePropertyAll(
          RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(GT.control),
            side: BorderSide(color: GT.rule),
          ),
        ),
      ),
      menuChildren: [
        if (g.active) ...[
          item(
            'Update permission',
            Icons.edit_outlined,
            () => PermissionSheet.show(context, agent, existing: g),
          ),
          item(
            'Revoke permission',
            Icons.remove_moderator_outlined,
            () => revokePermission(context, g),
            danger: true,
          ),
        ] else
          item(
            'Renew permission',
            Icons.refresh_rounded,
            () => PermissionSheet.show(context, agent, existing: g),
          ),
      ],
      builder: (context, menu, _) => IconButton(
        tooltip: 'Edit permission',
        padding: EdgeInsets.zero,
        visualDensity: VisualDensity.compact,
        constraints: const BoxConstraints(minWidth: 36, minHeight: _titleLine),
        icon: Icon(Icons.edit_outlined, size: 20, color: GT.ink2),
        onPressed: () => menu.isOpen ? menu.close() : menu.open(),
      ),
    );
  }
}

/// What a history entry says: renewing reads as renewed, not just updated.
String historyTitle(AuditLog l) =>
    l.action == 'grant_updated' && l.metadata['renewed'] == true
    ? 'Permission renewed'
    : logTitle(l);

/// When, plus what changed (for updates) or where (for sign-ins and checks).
String historyDetail(AuditLog l) {
  final parts = <String>[when(l.createdAt)];
  if (l.action == 'grant_updated' || l.action == 'grant_created') {
    final f = l.metadata['consentedFields'];
    // The count, not the names: a long list would swamp the history.
    if (f is List) parts.add(detailCount(f.length));
    final until = DateTime.tryParse('${l.metadata['expiresAt'] ?? ''}');
    if (until != null) parts.add('until ${when(until.toLocal())}');
  } else if (l.partnerName != null) {
    parts.add(l.partnerName!);
  }
  if (isDeclined(l)) {
    parts.add('declined');
  } else if (l.result != 'allowed') {
    parts.add('denied');
  }
  return parts.join(' · ');
}

/// One name on a permission's tab line. The open one is darker, with a rounded bar
/// under it in the brand colour, as wide as the name.

class _HistoryLine extends StatelessWidget {
  const _HistoryLine({
    required this.icon,
    required this.title,
    required this.detail,
    this.denied = false,
  });
  final IconData icon;
  final String title;
  final String detail;
  final bool denied;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 16, color: denied ? GT.danger : GT.ink3),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: T.secondary(color: GT.ink)),
              Text(detail, style: T.secondary(color: GT.ink3)),
            ],
          ),
        ),
      ],
    ),
  );
}

const _providers = ['claude', 'chatgpt', 'grok', 'other'];
const _providerLabels = {
  'claude': 'Claude',
  'chatgpt': 'ChatGPT',
  'grok': 'Grok',
  'other': 'Other AI',
};

/// How each AI is connected, in a line. It is the tooltip on that AI's row in the
/// Connect sheet, so the way in is there to read before the row is even opened.
const _providerHints = {
  'claude':
      'Opens Claude with Assentry already filled in: review it and confirm.',
  'chatgpt':
      "Copy Assentry's address, then add it in ChatGPT as a new connector.",
  'grok': "Copy Assentry's address, then add it in Grok, under Connectors.",
  'other':
      "Copy Assentry's address, then paste it into your AI as a new connector.",
};

const _settingsUrls = {
  'chatgpt': 'https://chatgpt.com/',
  'grok': 'https://grok.com/connectors',
};

String _claudeUrl(String mcp) =>
    'https://claude.ai/customize/connectors?modal=add-custom-connector&connectorName=Assentry&connectorUrl=${Uri.encodeComponent(mcp)}';

/// "Connect an agent": choose your AI, then connect. Each AI can be connected once
/// ("Other AI" covers many, so it's never taken).
abstract final class ConnectSheet {
  static Future<void> show(BuildContext context) => showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: GT.dark ? const Color(0xFF111111) : GT.page,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(GT.sheet)),
    ),
    builder: (_) => const _Connect(),
  );
}

class _Connect extends StatefulWidget {
  const _Connect();
  @override
  State<_Connect> createState() => _ConnectState();
}

class _ConnectState extends State<_Connect> {
  String? _chosen;
  bool _copied = false;
  final _scroll = ScrollController();
  final _rowKeys = {for (final p in _providers) p: GlobalKey()};

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  /// Opens one AI (closing any other) or closes it; once it has dropped open, the
  /// list scrolls just enough to show all of it.
  void _toggle(String p) {
    setState(() {
      _chosen = _chosen == p ? null : p;
      _copied = false;
    });
    if (_chosen == null) return;
    final wait = Settings.instance.reduceMotion
        ? Duration.zero
        : const Duration(milliseconds: 240);
    Future.delayed(wait, () {
      if (!mounted || _chosen != p) return;
      final row = _rowKeys[p]!.currentContext;
      if (row == null || !row.mounted) return;
      Scrollable.ensureVisible(
        row,
        duration: wait,
        curve: Curves.easeOut,
        alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
      );
    });
  }

  Set<String> get _connected => {
    for (final a in Store.instance.agents ?? const <Agent>[])
      if (a.active && a.platform != 'other') a.platform,
  };

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Store.instance,
      builder: (context, _) {
        final connected = _connected;
        // What opens under one AI: a line saying what happens, then how to connect.
        Widget actions(String p) {
          final label = _providerLabels[p]!;
          final explain = p == 'claude'
              ? 'It opens Claude with everything filled in. Just review and confirm.'
              : 'Copy the address, then paste it into $label as a new connector.';
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(explain, style: T.secondary()),
              const SizedBox(height: 12),
              if (p == 'claude')
                Button(
                  'Connect with Claude',
                  icon: Icons.open_in_new_rounded,
                  expand: true,
                  onTap: () {
                    launchUrl(
                      Uri.parse(_claudeUrl(Config.mcpUrl)),
                      mode: LaunchMode.externalApplication,
                    );
                    Navigator.of(context).pop();
                    Toast.show(
                      'Your agent shows up here once Claude connects.',
                      log: false,
                    );
                  },
                )
              else ...[
                // The address, with its copy icon right at the end of it, then a forward
                // arrow to open the AI where it's pasted.
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.fromLTRB(12, 4, 4, 4),
                  decoration: BoxDecoration(
                    color: GT.dark ? const Color(0x0DFFFFFF) : GT.card,
                    borderRadius: BorderRadius.circular(GT.control),
                    border: Border.all(color: GT.cardBorder),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: SelectableText(
                          Config.mcpUrl,
                          style: T.body().copyWith(
                            fontFamily: 'Menlo',
                            fontSize: 13.5,
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: _copied ? 'Copied' : 'Copy address',
                        icon: Icon(
                          _copied ? Icons.check_rounded : Icons.copy_rounded,
                          size: 20,
                          color: _copied ? GT.success : GT.brand,
                        ),
                        onPressed: () async {
                          await Clipboard.setData(
                            ClipboardData(text: Config.mcpUrl),
                          );
                          Haptics.select();
                          setState(() => _copied = true);
                          Toast.show('Address copied', log: false);
                        },
                      ),
                      // Then straight to where it's pasted, for the AIs that have one.
                      if (_settingsUrls[p] != null)
                        IconButton(
                          tooltip: 'Open $label',
                          icon: Icon(
                            Icons.arrow_forward_rounded,
                            size: 20,
                            color: GT.brand,
                          ),
                          onPressed: () => launchUrl(
                            Uri.parse(_settingsUrls[p]!),
                            mode: LaunchMode.externalApplication,
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ],
          );
        }

        // The AIs, with one (or none) open.
        // The AIs in one card, like the agents on the page: each drops open in place.
        // The card spans the sheet, in line with its title (no page margins of its own).
        Widget list(String? open, {required bool live}) => CardBox(
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              for (var i = 0; i < _providers.length; i++) ...[
                if (i > 0) Divider(indent: 16, height: 1, color: GT.rule),
                _ProviderRow(
                  key: live ? _rowKeys[_providers[i]] : null,
                  platform: _providers[i],
                  label: _providerLabels[_providers[i]]!,
                  hint: _providerHints[_providers[i]]!,
                  open: _providers[i] == open,
                  disabled: connected.contains(_providers[i]),
                  animate: live,
                  onTap: () => _toggle(_providers[i]),
                  child: actions(_providers[i]),
                ),
              ],
            ],
          ),
        );

        return SingleChildScrollView(
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              20,
              10,
              20,
              20 + MediaQuery.paddingOf(context).bottom,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Center(
                  child: Container(
                    width: 36,
                    height: 4,
                    decoration: BoxDecoration(
                      color: GT.rule,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text('Connect an agent', style: T.title()),
                const SizedBox(height: 16),
                // Each AI opens under its own name when tapped (one at a time);
                // an AI already connected can't be opened. The sheet is as tall as
                // the closed list (laid out hidden underneath), so it fits; an AI's
                // steps drop down inside it, pushing the AIs below down and scrolling
                // the list just enough to show them. The sheet never grows or moves.
                Stack(
                  children: [
                    IgnorePointer(
                      child: ExcludeSemantics(
                        child: Visibility(
                          visible: false,
                          maintainSize: true,
                          maintainAnimation: true,
                          maintainState: true,
                          child: list(null, live: false),
                        ),
                      ),
                    ),
                    Positioned.fill(
                      child: ScrollConfiguration(
                        behavior: ScrollConfiguration.of(context)
                            .copyWith(scrollbars: false),
                        child: SingleChildScrollView(
                          controller: _scroll,
                          child: list(_chosen, live: true),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// One AI in the Connect sheet: its name, and under it (when open) how to connect it.
class _ProviderRow extends StatelessWidget {
  const _ProviderRow({
    super.key,
    required this.platform,
    required this.label,
    required this.hint,
    required this.open,
    required this.disabled,
    required this.onTap,
    required this.child,
    this.animate = true,
  });
  final String platform;
  final String label;

  /// How this AI is connected, in a line: its tooltip, and what a screen reader
  /// reads out after its name.
  final String hint;
  final bool open;
  final bool disabled;
  final bool animate;
  final VoidCallback onTap;
  final Widget child;
  @override
  Widget build(BuildContext context) {
    final reduce = Settings.instance.reduceMotion || !animate;
    final body = Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
      child: child,
    );
    // The same row as an agent's on the page: its tile, its name, a grey arrow that
    // turns over, and what it holds dropping open in place underneath.
    return Opacity(
      opacity: disabled ? 0.45 : 1,
      child: Column(
        children: [
          Tooltip(
            message: disabled ? '$label is already connected.' : hint,
            triggerMode: TooltipTriggerMode.longPress,
            showDuration: const Duration(seconds: 5),
            child: Pressable(
              semantics: disabled
                  ? '$label, already connected'
                  : '${open ? '$label, open' : label}. $hint',
              onTap: disabled
                  ? null
                  : () {
                      Haptics.select();
                      onTap();
                    },
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
                child: Row(
                  children: [
                    AgentTile(platform: platform),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        disabled ? '$label (Already connected)' : label,
                        style: T.rowTitle(),
                      ),
                    ),
                    if (!disabled)
                      AnimatedRotation(
                        turns: open ? 0.5 : 0,
                        duration: Duration(milliseconds: reduce ? 0 : 200),
                        child: Icon(Icons.expand_more_rounded, color: GT.ink3),
                      ),
                  ],
                ),
              ),
            ),
          ),
          // The hidden copies that size the sheet just show it, no animation.
          if (!animate)
            open ? body : const SizedBox(width: double.infinity)
          else
            AnimatedSize(
              duration: Duration(milliseconds: reduce ? 0 : 220),
              curve: Curves.easeOut,
              alignment: Alignment.topCenter,
              child: open ? body : const SizedBox(width: double.infinity),
            ),
        ],
      ),
    );
  }
}

/// Revoke, used on the list and the agent's page.
/// Brings a revoked agent back: the same connection, so the AI carries on without
/// connecting again. Its permission stays ended until the person renews it.
Future<bool> reactivateAgent(BuildContext context, Agent a) async {
  final ok = await confirmAction(
    context,
    title: 'Reactivate ${a.name}?',
    body: 'It can act for you again with the same connection. Its permission stays ended until you renew it.',
    action: 'Reactivate',
    danger: false,
  );
  if (!ok) return false;
  try {
    final res = await Api.instance.post('/agents/${a.id}/reactivate');
    await Store.instance.refreshDashboard();
    Toast.show(
      res['reconnect'] == true
          ? '${a.name} reactivated. Connect it again from your AI to use it.'
          : '${a.name} reactivated',
    );
    return true;
  } on ApiError catch (e) {
    Toast.show(e.message, error: true);
    return false;
  }
}

Future<bool> revokeAgent(BuildContext context, Agent a) async {
  final ok = await confirmAction(
    context,
    title: 'Revoke ${a.name}?',
    body: 'It is disconnected at once and its permissions end. To use it again, connect it again.',
    action: 'Revoke',
  );
  if (!ok) return false;
  try {
    await Api.instance.post('/agents/${a.id}/revoke');
    await Store.instance.refreshDashboard();
    Toast.show('${a.name} revoked');
    return true;
  } on ApiError catch (e) {
    Toast.show(e.message, error: true);
    return false;
  }
}
