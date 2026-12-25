import 'package:assentry/core/theme.dart';
import 'package:assentry/data/models.dart';
import 'package:assentry/data/store.dart';
import 'package:assentry/screens/activity/waiting_actions.dart';
import 'package:assentry/ui/activity_label.dart';
import 'package:assentry/ui/log_row.dart';
import 'package:assentry/ui/widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

AuditLog entry(
  String action,
  String result,
  String? reason, [
  Map<String, dynamic> metadata = const {},
]) => AuditLog.fromJson({
  'id': 'x',
  'action': action,
  'result': result,
  'reason': reason,
  'createdAt': DateTime.now().toUtc().toIso8601String(),
  'metadata': metadata,
});

void main() {
  test(
    'the same ask tried again is one entry: one notification, one entry',
    () {
      AuditLog asking(
        String id,
        String agentId, [
        String domain = 'shop.example.com',
      ]) => AuditLog.fromJson({
        'id': id,
        'action': 'agent_attempt',
        'result': 'allowed',
        'reason': 'awaiting_site',
        'createdAt': DateTime.now().toUtc().toIso8601String(),
        'agent': {'id': agentId, 'platform': 'claude', 'label': null},
        'partner': {'name': 'Shop', 'domain': domain},
        'metadata': {'via': 'sign_in'},
      });
      final folded = foldRepeats([
        asking('1', 'a1'),
        asking('2', 'a1'), // the same agent, site and ask: folded away
        asking('3', 'a1', 'other.example.com'), // another site: its own entry
        asking('4', 'a2'), // another agent: its own entry
        entry('site_allowed', 'allowed', 'ok'),
        entry('site_allowed', 'allowed', 'ok'), // not an ask: both are kept
      ]);
      expect([for (final l in folded) l.id], ['1', '3', '4', 'x', 'x']);
    },
  );

  test("an agent's attempts say what it tried and why", () {
    expect(
      logTitle(entry('sign_in_approved', 'allowed', 'awaiting_permission')),
      'Tried to sign in, needs your permission',
    );
    expect(
      logTitle(entry('sign_in_approved', 'allowed', 'ok')),
      'Sign-in approved',
    );
    expect(
      logTitle(
        entry('agent_attempt', 'denied', 'domain_mismatch', {'via': 'sign_in'}),
      ),
      'Sign-in refused: code from another site',
    );
    expect(
      logTitle(
        entry('agent_attempt', 'allowed', 'awaiting_site', {'via': 'pass'}),
      ),
      'Asked for a sign-in pass, needs you to allow the site',
    );
    expect(
      logTitle(entry('agent_attempt', 'denied', 'something_new')),
      'Sign-in refused',
    );
    expect(
      isWaiting(entry('agent_attempt', 'allowed', 'awaiting_permission')),
      isTrue,
    );
    expect(
      isWaiting(entry('agent_attempt', 'denied', 'code_expired')),
      isFalse,
    );
    expect(isWaiting(entry('grant_created', 'allowed', 'awaiting_x')), isFalse);
  });

  test('a decline reads declined, not allowed', () {
    final d = entry('permission_request_declined', 'allowed', 'user_requested');
    expect(isDeclined(d), isTrue);
    expect(logTitle(d), 'Permission request declined');
    expect(
      logDetails(d, null).firstWhere((e) => e.$1 == 'Result').$2,
      'Declined',
    );
    expect(isDeclined(entry('site_declined', 'allowed', null)), isTrue);
    expect(isDeclined(entry('grant_created', 'allowed', null)), isFalse);
  });

  testWidgets(
    'a waiting attempt reads "waiting" in amber with its answer buttons; once answered or run out "unanswered"; a refused one "denied"',
    (t) async {
      GT.current = Palette.navy;
      const agent = {'id': 'a1', 'platform': 'claude', 'label': null};
      Store.instance.notices = Notices(
        count: 1,
        permissions: [
          PermissionAsk.fromJson({'id': 'pr1', 'agent': agent}),
        ],
      );
      addTearDown(() => Store.instance.notices = const Notices());
      AuditLog held(String agentId) => AuditLog.fromJson({
        'id': 'h-$agentId',
        'action': 'sign_in_approved',
        'result': 'allowed',
        'reason': 'awaiting_permission',
        'createdAt': DateTime.now().toUtc().toIso8601String(),
        'agent': {...agent, 'id': agentId},
        'metadata': {},
      });
      await t.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                LogRow(log: held('a1'), showResult: true),
                LogRow(log: held('a2'), showResult: true),
                LogRow(
                  log: entry('agent_attempt', 'denied', 'code_expired', {
                    'via': 'sign_in',
                  }),
                  showResult: true,
                ),
              ],
            ),
          ),
        ),
      );
      expect(
        find.text('Tried to sign in, needs your permission'),
        findsNWidgets(2),
      );
      final chips = t.widgetList<StatusChip>(find.byType(StatusChip)).toList();
      expect(
        [for (final c in chips) (c.text, c.tone)],
        [
          ('waiting', Tone.warn),
          ('unanswered', Tone.neutral),
          ('denied', Tone.danger),
        ],
      );
      // Only the one still waiting has buttons: it never had a permission, so Set up.
      expect(find.byType(WaitingActions), findsOneWidget);
      expect(find.text('Not now'), findsOneWidget);
      expect(find.text('Set up'), findsOneWidget);
    },
  );
}
