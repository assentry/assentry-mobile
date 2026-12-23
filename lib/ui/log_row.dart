import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../core/theme.dart';
import '../data/models.dart';
import '../data/settings.dart';
import '../data/store.dart';
import '../screens/activity/waiting_actions.dart';
import 'activity_label.dart';
import 'format.dart';
import 'widgets.dart';

/// One thing that happened. Tap to open it in place and see the rest of what was
/// recorded, as a site's row on Sign-ins does.
class LogRow extends StatefulWidget {
  const LogRow({super.key, required this.log, this.showResult = false});
  final AuditLog log;

  /// Shows the result as a label (allowed, denied) instead of the time, as Overview does.
  final bool showResult;
  @override
  State<LogRow> createState() => _LogRowState();
}

class _LogRowState extends State<LogRow> {
  bool _open = false;

  // Answering an ask anywhere updates this row (its buttons go) straight away.
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Store.instance,
    builder: (context, _) => _row(context),
  );

  Widget _row(BuildContext context) {
    final l = widget.log;
    final ok = l.result == 'allowed';
    // An ended sign-in went through, but it's an ending: red, labelled "ended".
    final ended = isEnded(l);
    // The person turned something down: it went through as asked, but it's a no.
    final declined = isDeclined(l);
    // An agent's attempt still waiting on the person: amber, "waiting", with the
    // answer buttons under it. Once answered or run out it reads "unanswered", in grey.
    final ask = openAsk(l);
    final waiting = ask != null;
    final unanswered = isWaiting(l) && !waiting;
    final tint = waiting
        ? GT.warn
        : unanswered
        ? GT.ink3
        : ok && !ended && !declined
        ? GT.success
        : GT.danger;
    final reduce = Settings.instance.reduceMotion;
    final summary = widget.showResult
        // The label says allowed or denied; the line says when, and where.
        ? [when(l.createdAt), ?l.partnerName].join(' · ')
        : [
            if (l.agentName != null) l.agentName!,
            if (l.partnerName != null) l.partnerName!,
            if (declined) 'declined' else if (!ok) 'denied',
          ].join(' · ').orIfEmpty('Assentry');
    return Column(
      children: [
        Pressable(
          semantics: '${logTitle(l)}, $summary',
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
                  child: Icon(logIcon(l), size: 18, color: tint),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // One straight line, cut short with an ellipsis rather
                      // than wrapping, as every other row's title is.
                      Text(
                        logTitle(l),
                        style: T.rowTitle(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 2),
                      Text(summary, style: T.secondary()),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                // Every entry carries its label, here and on Other activity alike.
                // There the time keeps its place under it, since the day heading
                // above only says which day it was.
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    StatusChip(
                      waiting
                          ? 'waiting'
                          : unanswered
                          ? 'unanswered'
                          : ended
                          ? 'ended'
                          : declined
                          ? 'declined'
                          : l.result,
                      tone: waiting
                          ? Tone.warn
                          : unanswered
                          ? Tone.neutral
                          : ok && !ended && !declined
                          ? Tone.success
                          : Tone.danger,
                    ),
                    if (!widget.showResult) ...[
                      const SizedBox(height: 3),
                      Text(
                        DateFormat.jm().format(l.createdAt),
                        style: T
                            .secondary(color: GT.ink3)
                            .copyWith(fontSize: 12.5),
                      ),
                    ],
                  ],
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
        ?(ask == null ? null : WaitingActions(ask: ask)),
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
                        DetailLine(k, v),
                    ],
                  ),
                ),
        ),
      ],
    );
  }
}

/// One line of an opened row: the name in a fixed column, the value beside it, so every
/// opened row on every list lines up the same way.
class DetailLine extends StatelessWidget {
  const DetailLine(this.name, this.value, {super.key});
  final String name;
  final String value;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 6),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 92,
          child: Text(name, style: T.secondary(color: GT.ink3)),
        ),
        Expanded(
          child: Text(value, style: T.secondary(color: GT.ink)),
        ),
      ],
    ),
  );
}

/// An ended sign-in: recorded as allowed (the ending went through), shown as ended.
/// Something the person turned down (a site, an agent's permission request):
/// logged as done, but it reads "declined".
bool isDeclined(AuditLog l) =>
    (l.action == 'permission_request_declined' ||
        l.action == 'site_declined') &&
    l.result == 'allowed';

bool isEnded(AuditLog l) =>
    l.action == 'sign_in_ended' && l.result == 'allowed';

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
    (
      'Result',
      isEnded(l)
          ? 'Ended'
          : isDeclined(l)
          ? 'Declined'
          : isWaiting(l)
          ? (openAsk(l) == null ? 'Unanswered' : 'Waiting on you')
          : l.result == 'allowed'
          ? 'Allowed'
          : 'Denied',
    ),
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
      ('Site', m['site'] as String)
    else if (m['siteDomain'] is String)
      ('Site', m['siteDomain'] as String),
    // A code from another site: where the agent said it was.
    if (reason == 'domain_mismatch' && m['siteDomain'] is String)
      ('Agent was on', m['siteDomain'] as String),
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
  String orIfEmpty(String other) => isEmpty ? other : this;
}
