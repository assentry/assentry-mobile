import 'package:flutter/material.dart';

import '../../core/haptics.dart';
import '../../core/theme.dart';
import '../../data/action_log.dart';
import '../../data/api.dart';
import '../../data/models.dart';
import '../../ui/format.dart';
import '../../ui/sheets.dart';
import '../../ui/template/app_page.dart';
import '../../ui/toast.dart';
import '../../ui/widgets.dart';
import '../call/request_screen.dart';

/// Everything Assentry sent the person to get their attention (each notification,
/// urgent alert, ring and email: what it was about and when; tapping one opens the
/// request it was about), and everything they changed in the app, newest first.
/// A card each, newest first: every notification stands on its own, never folded
/// into another.
class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});
  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  List<AuditLog>? _items;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final items = await Api.instance.notifications();
      if (mounted) setState(() => (_items = items, _error = null));
    } on ApiError catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: ActionLog.instance,
      builder: (context, _) {
        final sent = _items;
        // What Assentry sent and what the person did, together, newest first.
        final log = ActionLog.instance;
        final rows = <(DateTime, String, Widget)>[
          for (final l in sent ?? const <AuditLog>[])
            if (!log.isCleared('sent:${l.id}'))
              (l.createdAt, 'sent:${l.id}', NotificationRow(log: l)),
          for (final a in log.items)
            if (!log.isCleared(a.id)) (a.at, a.id, ActionRow(action: a)),
        ]..sort((a, b) => b.$1.compareTo(a.$1));
        return AppPage(
          title: 'Notifications',
          subtitle: 'What Assentry sent you, and what you did',
          // Clear all, at the end of the header; only with something to clear.
          actions: [
            if (rows.isNotEmpty)
              RoundIcon(
                icon: Icons.clear_all_rounded,
                label: 'Clear all',
                onTap: () async {
                  final ok = await confirmAction(
                    context,
                    title: 'Clear all notifications?',
                    body:
                        'They are taken off this page. This cannot be undone.',
                    action: 'Clear all',
                  );
                  if (!ok) return;
                  await log.clearAll([for (final r in rows) r.$2]);
                  Toast.show('Notifications cleared', log: false);
                },
              ),
          ],
          onRefresh: _load,
          slivers: [
            if (sent == null && _error == null)
              const Box(Skeleton(rows: 4))
            else ...[
              if (_error != null)
                Box(
                  CardBox(
                    child: Text(
                      "Couldn't load what Assentry sent you. Pull to refresh.",
                      style: T.secondary(color: GT.ink3),
                    ),
                  ),
                ),
              if (rows.isEmpty && _error == null)
                Box(
                  CardBox(
                    child: Row(
                      children: [
                        Icon(Icons.notifications_none_rounded, color: GT.ink3),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            'Nothing yet. What Assentry sends you, and what you change here, shows up here.',
                            style: T.secondary(color: GT.ink2),
                          ),
                        ),
                      ],
                    ),
                  ),
                )
              else if (rows.isNotEmpty)
                Box(
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                      GT.margin,
                      GT.gap,
                      GT.margin,
                      0,
                    ),
                    // A card each: every notification stands on its own, with
                    // room between them. None is folded into another, and each
                    // swipes by itself.
                    child: Column(
                      children: [
                        for (final r in rows)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: CardBox(
                              padding: EdgeInsets.zero,
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(GT.radius),
                                child: _Swipe(
                                  key: ValueKey(r.$2),
                                  rowIds: [r.$2],
                                  child: r.$3,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
            ],
          ],
        );
      },
    );
  }
}

/// Something the person did in the app: what it was, and when.
class ActionRow extends StatelessWidget {
  const ActionRow({super.key, required this.action});
  final LoggedAction action;
  @override
  Widget build(BuildContext context) {
    final read = ActionLog.instance.isRead(action.id);
    return RowTile(
      leading: Icon(Icons.check_circle_outline_rounded, color: GT.success),
      title: action.message,
      titleColor: read ? GT.ink2 : null,
      subtitle: 'You · ${when(action.at)}',
      trailing: read ? null : const UnreadDot(),
      chevron: false,
      onTap: () => ActionLog.instance.markRead(action.id),
    );
  }
}

/// The small dot on a row not read yet.
class UnreadDot extends StatelessWidget {
  const UnreadDot({super.key});
  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Unread',
    child: Container(
      width: 8,
      height: 8,
      decoration: BoxDecoration(color: GT.brand, shape: BoxShape.circle),
    ),
  );
}

/// Swipe left to clear (it goes), right to mark read (it stays). A closed
/// stack swipes as one, for every row in it.
class _Swipe extends StatelessWidget {
  const _Swipe({super.key, required this.rowIds, required this.child});
  final List<String> rowIds;
  final Widget child;

  Widget _behind(Alignment side, Color color, IconData icon, String word) =>
      Container(
        color: color,
        alignment: side,
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: Colors.white, size: 20),
            const SizedBox(width: 6),
            Text(
              word,
              style: T.secondary(color: Colors.white, weight: FontWeight.w600),
            ),
          ],
        ),
      );

  @override
  Widget build(BuildContext context) => Dismissible(
    key: ValueKey(rowIds.join('|')),
    background: _behind(
      Alignment.centerLeft,
      GT.brand,
      Icons.done_all_rounded,
      'Read',
    ),
    secondaryBackground: _behind(
      Alignment.centerRight,
      GT.danger,
      Icons.delete_outline_rounded,
      'Clear',
    ),
    confirmDismiss: (direction) async {
      Haptics.select();
      if (direction == DismissDirection.startToEnd) {
        // Read: marked, and the row slides back into place.
        for (final id in rowIds) {
          await ActionLog.instance.markRead(id);
        }
        return false;
      }
      return true;
    },
    onDismissed: (_) => ActionLog.instance.clearAll(rowIds),
    child: child,
  );
}

/// One notification: how it reached the person, what it was about, who, and when.
class NotificationRow extends StatelessWidget {
  const NotificationRow({super.key, required this.log});
  final AuditLog log;

  @override
  Widget build(BuildContext context) {
    final m = log.metadata;
    final step = '${m['step'] ?? log.reason ?? ''}';
    final (IconData icon, String how) = switch (step) {
      'urgent' => (Icons.notification_important_outlined, 'Urgent alert'),
      'email' => (Icons.mail_outline_rounded, 'Email'),
      'notify' => (Icons.notifications_none_rounded, 'Notification'),
      _ => (Icons.ring_volume_rounded, 'Rang your phone'),
    };
    final about = '${m['about'] ?? 'Something needed you'}';
    final kind = m['kind'] as String?;
    final itemId = m['itemId'] as String?;
    final detail = [
      how,
      if (log.agentName != null) log.agentName!,
      when(log.createdAt),
    ].join(' · ');
    final rowId = 'sent:${log.id}';
    final read = ActionLog.instance.isRead(rowId);
    return RowTile(
      leading: Icon(
        icon,
        color: step == 'urgent' || how == 'Rang your phone'
            ? GT.warn
            : GT.brand,
      ),
      title: about,
      titleColor: read ? GT.ink2 : null,
      subtitle: detail,
      trailing: read ? null : const UnreadDot(),
      chevron: kind != null && itemId != null,
      // Opening it reads it.
      onTap: () {
        ActionLog.instance.markRead(rowId);
        if (kind != null && itemId != null) {
          RequestScreen.show(
            kind: kind,
            itemId: itemId,
            agentName: log.agentName,
          );
        }
      },
    );
  }
}
