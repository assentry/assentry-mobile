import 'package:assentry/core/theme.dart';
import 'package:assentry/data/models.dart';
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

  testWidgets(
    'a waiting attempt reads "waiting" in amber; a refused one "denied"',
    (t) async {
      GT.current = Palette.navy;
      await t.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                LogRow(
                  log: entry(
                    'agent_attempt',
                    'allowed',
                    'awaiting_permission',
                    {'via': 'sign_in'},
                  ),
                  showResult: true,
                ),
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
        findsOneWidget,
      );
      expect(find.text('Sign-in refused: code expired'), findsOneWidget);
      final chips = t.widgetList<StatusChip>(find.byType(StatusChip)).toList();
      expect(
        [for (final c in chips) (c.text, c.tone)],
        [('waiting', Tone.warn), ('denied', Tone.danger)],
      );
    },
  );
}
