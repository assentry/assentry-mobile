import 'package:flutter/material.dart';

import '../../core/theme.dart';
import '../../data/action_log.dart';
import '../../data/api.dart';
import '../../data/models.dart';
import '../../ui/format.dart';
import '../../ui/template/app_page.dart';
import '../../ui/widgets.dart';
import '../call/request_screen.dart';

/// Everything Assentry sent the person to get their attention (each notification,
/// urgent alert, ring and email: what it was about and when; tapping one opens the
/// request it was about), and everything they changed in the app, newest first.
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
        final rows = <(DateTime, Widget)>[
          for (final l in sent ?? const <AuditLog>[])
            (l.createdAt, NotificationRow(log: l)),
          for (final a in ActionLog.instance.items)
            (a.at, ActionRow(action: a)),
        ]..sort((a, b) => b.$1.compareTo(a.$1));
        return AppPage(
          title: 'Notifications',
          subtitle: 'What Assentry sent you, and what you did',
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
                Box(CardGroup(children: [for (final r in rows) r.$2])),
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
  Widget build(BuildContext context) => RowTile(
    leading: Icon(Icons.check_circle_outline_rounded, color: GT.success),
    title: action.message,
    subtitle: 'You · ${when(action.at)}',
    chevron: false,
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
    return RowTile(
      leading: Icon(
        icon,
        color: step == 'urgent' || how == 'Rang your phone'
            ? GT.warn
            : GT.brand,
      ),
      title: about,
      subtitle: detail,
      onTap: kind == null || itemId == null
          ? null
          : () => RequestScreen.show(
              kind: kind,
              itemId: itemId,
              agentName: log.agentName,
            ),
    );
  }
}
