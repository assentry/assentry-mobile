import 'package:flutter/material.dart';

import '../../core/haptics.dart';
import '../../core/theme.dart';
import '../../data/models.dart';
import '../../data/settings.dart';
import '../../ui/activity_label.dart';
import '../../ui/format.dart';
import '../../data/live.dart';
import '../../data/push.dart';
import '../../data/auth.dart';
import '../../data/store.dart';
import '../../ui/log_row.dart';
import '../../ui/nav.dart';
import '../../ui/template/app_page.dart';
import '../../ui/widgets.dart';
import '../../ui/scroll_to_top.dart';
import '../../ui/swipe_panels.dart';
import '../activity/waiting_actions.dart';
import '../agents/agents_screen.dart' show detailCount;
import 'active_activities.dart';

/// The website's Overview: the three numbers, then Recent activity and Active activities,
/// swiped between sideways (Recent first).
/// On the phone the "Needs you" card leads, since that is what people open the app for.
class OverviewScreen extends StatefulWidget {
  const OverviewScreen({super.key});
  @override
  State<OverviewScreen> createState() => _OverviewScreenState();
}

class _OverviewScreenState extends State<OverviewScreen> with ScrollToTop {
  @override
  int get tabIndex => Nav.overview;

  /// Recent activity shows the latest six, an agent's repeated asks folded into one.
  static const _recent = 6;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([
        Store.instance,
        Auth.instance,
        Push.instance,
        Settings.instance,
      ]),
      builder: (context, _) {
        final s = Store.instance;
        final asks = needsYouNotices();
        final waiting =
            asks.count > 0 || asks.sites > 0 || asks.permissions.isNotEmpty;
        final loading = s.agents == null || s.grants == null || s.logs == null;
        final logs = s.logs ?? const [];
        // The panel's name is on the line above it now, so the card has no
        // title of its own.
        final recent = CardGroup(
          gap: 0,
          children: [
            if (logs.isEmpty)
              const EmptyLine(
                "Nothing's happened yet. Connect an agent, then open it under Agents to grant it permission.",
              )
            else ...[
              for (final log in foldRepeats(logs).take(_recent))
                LogRow(key: ValueKey(log.id), log: log, showResult: true),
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
        );
        return AppPage(
          title: 'Overview',
          subtitle: "What your agents are authorised to do",
          controller: scroll,
          onRefresh: s.refreshAll,
          lead: const _NeedsYou(),
          // Something waiting floats over the page, like a notification: the
          // page keeps its place whether the card is there or not, and opening
          // the stack never pushes anything down. "All set" has nothing to say,
          // so it stands in the flow rather than covering what is under it.
          leadFloats: waiting,
          leadBlur: needsYouOpen,
          onLeadBlurTap: () => needsYouOpen.value = false,
          slivers: [
            // The room the floating card rests in, so the card under it shows
            // whole. It follows the card's own height, whatever is waiting.
            if (waiting)
              Box(
                ValueListenableBuilder<double>(
                  valueListenable: needsYouResting,
                  builder: (_, h, _) => SizedBox(height: h),
                ),
              ),
            Box(
              Padding(
                // Under a floating card the room above is smaller: the card's
                // own edge and shadow already stand it off the page, so the
                // full gap would read as a hole.
                padding: EdgeInsets.fromLTRB(
                  GT.margin,
                  waiting ? 8 : GT.gap,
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
            // Nothing reaches this phone. It goes here, under the numbers,
            // because the only reason it was seen at all is that the app is
            // open, which is the very thing that will not be true next time.
            if (Push.instance.blocked) const Box(_TurnOnNotifications()),
            if (LiveStatus.allowed == false) const Box(_TurnOnLiveActivities()),
            if (loading)
              const Box(Skeleton(rows: 4))
            else
              Box(
                // Recent activity, then Active activities, swiped between
                // sideways or picked by name. Both names show from the start,
                // like History and Granted permission on an agent's permission,
                // so the panel you are not on is never hidden.
                SwipePanels(
                  labels: const ['Recent activity', 'Active activities'],
                  header: panelTabs(
                    const ['Recent activity', 'Active activities'],
                    // In line with the cards under them: the page margin, plus
                    // the 6 a card group's own title is inset by.
                    // The room that stood above a card group's own title now
                    // stands above the names, so they sit off the card above and
                    // close to the panel they name.
                    padding: const EdgeInsets.fromLTRB(
                      GT.margin + 6,
                      GT.gap,
                      GT.margin + 6,
                      8,
                    ),
                  ),
                  pages: [recent, const ActiveActivities()],
                ),
              ),
          ],
        );
      },
    );
  }
}

/// The phone is not allowed to show the waiting card, so the lock screen has
/// nothing on it to answer and the Dynamic Island stays empty. iOS asks once,
/// the first time a card is started, and remembers a no; nothing afterwards
/// says why the card stopped appearing, so the app has to.
class _TurnOnLiveActivities extends StatelessWidget {
  const _TurnOnLiveActivities();

  @override
  Widget build(BuildContext context) {
    return CardGroup(
      border: GT.warn,
      children: [
        RowTile(
          leading: Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: GT.warnBg,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              Icons.pending_actions_outlined,
              size: 18,
              color: GT.warn,
            ),
          ),
          title: 'Turn on Live Activities',
          subtitle:
              'Without them a waiting sign-in has no card to answer on the lock screen.',
          chevron: true,
          onTap: () {
            Haptics.select();
            // The same place: one screen in Settings carries both.
            Push.instance.openSettings();
          },
        ),
      ],
    );
  }
}

/// The phone is not allowed to notify, so an agent waiting on a closed app
/// reaches nobody. Tapping asks, or opens the phone's settings if it was asked
/// once already and told no.
class _TurnOnNotifications extends StatelessWidget {
  const _TurnOnNotifications();

  @override
  Widget build(BuildContext context) {
    final p = Push.instance;
    final denied = p.status == 'denied';
    return CardGroup(
      border: GT.warn,
      children: [
        RowTile(
          leading: Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: GT.warnBg,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              Icons.notifications_off_outlined,
              size: 18,
              color: GT.warn,
            ),
          ),
          title: 'Turn on notifications',
          subtitle: denied
              ? 'Blocked in your phone settings. Until they are on, nothing reaches you while the app is closed.'
              : 'Until they are on, nothing reaches you while the app is closed.',
          chevron: true,
          onTap: () {
            Haptics.select();
            if (denied) {
              p.openSettings();
            } else {
              p.requestPermission();
            }
          },
        ),
      ],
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

/// What's waiting on the person, each line going straight there (a permission
/// drops open in place). More than one stack like an iPhone's notifications: the
/// newest shows, with how many more and the edges of the rest beneath; tapping
/// opens them all out, each in its own card, and swiping them up folds them
/// back.
/// Sample asks, only with `flutter run --dart-define=DEMO=true`, for looking at
/// the Needs you stack on a phone that has nothing waiting. They are drawn, never
/// sent: the shipped app has no such flag, and nothing here reaches the service.
const _demo = bool.fromEnvironment('DEMO');

/// What has been swiped away. Clearing a card does not answer it: the agent is
/// still waiting and the ask is still on Activity and in Notifications. It only
/// takes the card off this page, the way clearing a notification does, and it
/// lasts as long as the app is running. The sites and details cards are keyed by
/// their count, so a new one coming in brings the card back.
final needsYouCleared = ValueNotifier<Set<String>>(const {});

/// Whether the Needs you stack is opened out. The page watches it so it can
/// blur itself back behind the cards.
final needsYouOpen = ValueNotifier<bool>(false);

/// The room above and below a single ask once the stack is open. It brings an
/// opened card to the height the stacked one stands at, where its own second
/// line does the same job, so the corner radius reads alike on every card
/// rather than rounding a thin one into a pill.
const _cardPad = 11.0;

/// How tall the Needs you card stands when it is at rest. The page keeps this
/// much room at its top, so the card below is never covered. Opening the stack
/// does not change it: that grows over the page instead of moving it.
final needsYouResting = ValueNotifier<double>(0);

/// Hands its child's height up after each layout.
class _Measured extends StatefulWidget {
  const _Measured({required this.child, required this.onHeight});
  final Widget child;
  final ValueChanged<double> onHeight;
  @override
  State<_Measured> createState() => _MeasuredState();
}

class _MeasuredState extends State<_Measured> {
  final _key = GlobalKey();

  @override
  Widget build(BuildContext context) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final box = _key.currentContext?.findRenderObject() as RenderBox?;
      if (box != null && box.hasSize) widget.onHeight(box.size.height);
    });
    return KeyedSubtree(key: _key, child: widget.child);
  }
}

/// What the Needs you card is working from: the samples when the flag is on and
/// nothing is really waiting, otherwise what the service says.
Notices needsYouNotices() {
  final n = Store.instance.notices;
  if (_demo && n.count == 0 && n.sites == 0 && n.permissions.isEmpty) {
    return _demoNotices();
  }
  return n;
}

Notices _demoNotices() => Notices(
  count: 2,
  sites: 1,
  permissions: [
    PermissionAsk.fromJson(const {
      'id': 'demo-1',
      'agent': {'id': 'demo-a1', 'platform': 'claude', 'label': 'Claude'},
      'site': {'name': 'Demo Shop', 'domain': 'shop.example.com'},
    }),
    PermissionAsk.fromJson(const {
      'id': 'demo-2',
      'agent': {'id': 'demo-a2', 'platform': 'chatgpt', 'label': 'ChatGPT'},
    }),
  ],
);

class _NeedsYou extends StatefulWidget {
  const _NeedsYou();
  @override
  State<_NeedsYou> createState() => _NeedsYouState();
}

class _NeedsYouState extends State<_NeedsYou> {
  bool _open = false;

  @override
  void initState() {
    super.initState();
    needsYouOpen.addListener(_sync);
  }

  void _sync() {
    if (!mounted || _open == needsYouOpen.value) return;
    setState(() => _open = needsYouOpen.value);
  }

  @override
  void dispose() {
    needsYouOpen.removeListener(_sync);
    needsYouOpen.value = false;
    super.dispose();
  }

  /// Keeps the page's reserved room in step with the card at rest. The open
  /// stack is not measured: it is meant to overhang.
  Widget _measure(List<Widget> rows, Widget child) => _Measured(
    onHeight: (h) {
      if (!_open && rows.isNotEmpty) needsYouResting.value = h;
    },
    child: child,
  );

  void _clear(List<String> ids) {
    Haptics.select();
    needsYouCleared.value = {...needsYouCleared.value, ...ids};
  }

  Widget _behind(Alignment side) => DecoratedBox(
    // Rounded like the card that slides off it, so the corners agree.
    decoration: BoxDecoration(
      color: GT.danger,
      borderRadius: BorderRadius.circular(GT.radius),
    ),
    child: Align(
      alignment: side,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.clear_rounded, color: Colors.white, size: 18),
            const SizedBox(width: 6),
            Text(
              'Clear',
              style: T.secondary(color: Colors.white, weight: FontWeight.w600),
            ),
          ],
        ),
      ),
    ),
  );

  /// A card that swipes away, either way, to clear it. The card travels with
  /// the finger and the red shows behind it. [ids] is what goes with it: one
  /// card on its own, or every card in the stack when a shut stack is swiped.
  Widget _clearable({
    required String tag,
    required List<String> ids,
    required Widget child,
  }) => Dismissible(
    key: ValueKey('clear:$tag'),
    background: _behind(Alignment.centerLeft),
    secondaryBackground: _behind(Alignment.centerRight),
    onDismissed: (_) => _clear(ids),
    child: child,
  );

  Widget _edge(double inset) => Padding(
    padding: EdgeInsets.symmetric(horizontal: inset),
    child: Container(
      height: 5,
      decoration: BoxDecoration(
        color: GT.card,
        border: Border(
          left: BorderSide(color: GT.cardBorder),
          right: BorderSide(color: GT.cardBorder),
          bottom: BorderSide(color: GT.cardBorder),
        ),
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(GT.radius)),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([Store.instance, needsYouCleared]),
      builder: (context, _) {
        final n = needsYouNotices();
        final cleared = needsYouCleared.value;
        final all = <(String, Widget)>[
          for (final ask in n.permissions)
            (
              'ask:${ask.id}',
              _PermissionNeed(key: ValueKey('ask:${ask.id}'), ask: ask),
            ),
          if (n.sites > 0)
            (
              'sites:${n.sites}',
              _NeedRow(
                icon: Icons.hourglass_top_rounded,
                text: sitesWaitingLine(n.sites),
                sub: 'Their sign-ins are held until you answer',
                onTap: () {
                  Nav.activityTab.value = 0;
                  Nav.goTab(Nav.activity);
                },
              ),
            ),
          if (n.count > 0)
            (
              'details:${n.count}',
              _NeedRow(
                icon: Icons.person_outline_rounded,
                text: detailsWaitingLine(n.count),
                sub: 'A site has asked you for them',
                onTap: () => Nav.goTab(Nav.profile),
              ),
            ),
        ].where((r) => !cleared.contains(r.$1)).toList();
        final ids = [for (final r in all) r.$1];
        final rows = [for (final r in all) r.$2];
        // A stack of one, or nothing left to stack, is just the card.
        if (rows.length < 2 && _open) {
          _open = false;
          WidgetsBinding.instance.addPostFrameCallback(
            (_) => needsYouOpen.value = false,
          );
        }
        final reduce = Settings.instance.reduceMotion;
        if (rows.length > 1 && !_open) {
          final more = rows.length - 1;
          return _measure(
            rows,
            // Swiped either way, a shut stack clears every card in it at once.
            _clearable(
              tag: 'stack:${ids.join('|')}',
              ids: ids,
              child: Semantics(
                button: true,
                label: '$more more. Show all',
                // Dragging the stack down opens it out, the same as tapping it;
                // dragging the open one back up folds it.
                child: GestureDetector(
                  behavior: HitTestBehavior.translucent,
                  onVerticalDragEnd: (d) {
                    if ((d.primaryVelocity ?? 0) <= 150) return;
                    Haptics.select();
                    needsYouOpen.value = true;
                  },
                  child: Column(
                    children: [
                      // No coloured ring and no deep card: an iPhone's notification
                      // is a plain card. The amber is carried by the row's own icon.
                      CardBox(
                        padding: EdgeInsets.zero,
                        child: Pressable(
                          semantics: '$more more',
                          onTap: () {
                            Haptics.select();
                            needsYouOpen.value = true;
                          },
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              // The newest, shown; tapping opens the stack, not it.
                              IgnorePointer(child: rows.first),
                              Padding(
                                padding: const EdgeInsets.fromLTRB(
                                  42,
                                  0,
                                  16,
                                  5,
                                ),
                                // Green: the one line on the card that is a way
                                // in, rather than a thing waiting on you.
                                child: Text(
                                  '$more more',
                                  style: T
                                      .secondary(
                                        color: GT.success,
                                        weight: FontWeight.w600,
                                      )
                                      .copyWith(fontSize: 12.5),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      _edge(10),
                      if (more > 1) _edge(22),
                    ],
                  ),
                ),
              ),
            ),
          );
        }
        // Opened, each ask stands alone in its own card, as the notifications
        // do on their own page: none is folded in with another.
        final card = rows.isEmpty
            ? CardBox(
                padding: EdgeInsets.zero,
                child: SizedBox(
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
                ),
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var i = 0; i < rows.length; i++)
                    Padding(
                      padding: EdgeInsets.only(
                        bottom: i == rows.length - 1 ? 0 : 8,
                      ),
                      // Opened, each card swipes away by itself.
                      child: _clearable(
                        tag: ids[i],
                        ids: [ids[i]],
                        child: CardBox(
                          padding: const EdgeInsets.symmetric(
                            vertical: _cardPad,
                          ),
                          child: rows[i],
                        ),
                      ),
                    ),
                ],
              );
        if (rows.length < 2) return _measure(rows, card);
        return _measure(
          rows,
          AnimatedSize(
            duration: Duration(milliseconds: reduce ? 0 : 220),
            curve: Curves.easeOutCubic,
            alignment: Alignment.topCenter,
            // Swipe the open stack up to fold it back, as on an iPhone. There is
            // no button for it: the gesture is the way.
            child: GestureDetector(
              behavior: HitTestBehavior.translucent,
              onVerticalDragEnd: (d) {
                if ((d.primaryVelocity ?? 0) >= -150) return;
                Haptics.select();
                needsYouOpen.value = false;
              },
              child: card,
            ),
          ),
        );
      },
    );
  }
}

/// A card's words: what it is, and under it what it is about. Each is kept to
/// one straight line, cut short rather than wrapped, so every card stands the
/// same height.
class _NeedLines extends StatelessWidget {
  const _NeedLines({required this.title, required this.sub});
  final String title;
  final String sub;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    mainAxisSize: MainAxisSize.min,
    children: [
      Text(
        title,
        style: T.body(weight: FontWeight.w600).copyWith(height: 1.15),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      const SizedBox(height: 1),
      Text(
        sub,
        style: T.secondary(color: GT.ink3).copyWith(height: 1.2),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
    ],
  );
}

/// An agent waiting for its permission: tapping drops it open in place (never the
/// call screen) with what it's about and the answer buttons, Not now and Renew
/// (Set up, if it never had one).
class _PermissionNeed extends StatefulWidget {
  const _PermissionNeed({super.key, required this.ask});
  final PermissionAsk ask;
  @override
  State<_PermissionNeed> createState() => _PermissionNeedState();
}

class _PermissionNeedState extends State<_PermissionNeed> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final ask = widget.ask;
    final g = ask.grant;
    final reduce = Settings.instance.reduceMotion;
    final text = g == null
        ? '${ask.agent.name} needs a permission'
        : '${ask.agent.name} needs its permission renewed';
    final permission = g == null
        ? 'Never had one'
        : g.revokedAt != null
        ? 'Revoked ${when(g.revokedAt!)}'
        : 'Expired ${when(g.expiresAt)}';
    final site = ask.siteName ?? ask.siteDomain;
    final sub = site == null ? permission : '$site · $permission';
    return Column(
      children: [
        Pressable(
          semantics: _open ? '$text, open. $sub' : '$text. $sub',
          onTap: () {
            Haptics.select();
            setState(() => _open = !_open);
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(width: 16),
                SizedBox(
                  height: 20,
                  child: Center(
                    child: Icon(
                      Icons.shield_outlined,
                      color: GT.warn,
                      size: 20,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _NeedLines(title: text, sub: sub),
                ),
                SizedBox(
                  height: 20,
                  child: Center(
                    child: AnimatedRotation(
                      turns: _open ? 0.5 : 0,
                      duration: Duration(milliseconds: reduce ? 0 : 200),
                      child: Icon(
                        Icons.expand_more_rounded,
                        color: GT.ink3,
                        size: 20,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
              ],
            ),
          ),
        ),
        AnimatedSize(
          duration: Duration(milliseconds: reduce ? 0 : 260),
          curve: Curves.easeOutCubic,
          alignment: Alignment.topCenter,
          child: !_open
              ? const SizedBox(width: double.infinity)
              : Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(left: 34, bottom: 6),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            DetailLine('Agent', ask.agent.name),
                            if (ask.siteName != null || ask.siteDomain != null)
                              DetailLine(
                                'Site',
                                [
                                  ?ask.siteName,
                                  if (ask.siteDomain != null &&
                                      ask.siteDomain != ask.siteName)
                                    ask.siteDomain!,
                                ].join(' · '),
                              ),
                            if (ask.requestedAt != null)
                              DetailLine('Asked', when(ask.requestedAt!)),
                            DetailLine('Permission', permission),
                            if (g != null)
                              DetailLine(
                                'Shared',
                                g.consentedFields.isEmpty
                                    ? 'No details'
                                    : detailCount(g.consentedFields.length),
                              ),
                          ],
                        ),
                      ),
                      WaitingActions(
                        ask: ask,
                        padding: const EdgeInsets.fromLTRB(34, 4, 0, 14),
                      ),
                    ],
                  ),
                ),
        ),
      ],
    );
  }
}

class _NeedRow extends StatelessWidget {
  const _NeedRow({
    required this.icon,
    required this.text,
    required this.sub,
    required this.onTap,
  });
  final IconData icon;
  final String text;

  /// The line under the title. A card says what it is about, not only what it
  /// is called, the way a notification does.
  final String sub;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Pressable(
    semantics: '$text. $sub',
    onTap: onTap,
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(width: 16),
          SizedBox(
            height: 20,
            child: Center(child: Icon(icon, color: GT.warn, size: 20)),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: _NeedLines(title: text, sub: sub),
          ),
          SizedBox(
            height: 20,
            child: Center(
              child: Icon(
                Icons.chevron_right_rounded,
                color: GT.ink3,
                size: 20,
              ),
            ),
          ),
          const SizedBox(width: 10),
        ],
      ),
    ),
  );
}
