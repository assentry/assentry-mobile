import 'package:assentry/data/live.dart';
import 'package:assentry/data/models.dart';
import 'package:assentry/data/ring.dart';
import 'package:assentry/data/store.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

SiteRow waiting({
  required String id,
  required String name,
  String? domain,
  String platform = 'claude',
  String? label,
  required Duration ago,
}) => SiteRow(
  id: id,
  site: SiteRef(name: name, domain: domain),
  agent: AgentRef(id: 'a1', platform: platform, label: label),
  asksFor: const [],
  requestedAt: DateTime.now().subtract(ago),
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final calls = <MethodCall>[];
  final rings = <String>[];
  tearDown(Ringer.stop);
  setUp(() {
    calls.clear();
    rings.clear();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('io.assentry.app/ring'), (
          c,
        ) async {
          rings.add(c.method);
          return null;
        });
    LiveStatus.forget();
    Store.instance.sites = null;
    Store.instance.noticesKnown = true;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('io.assentry.app/live'), (
          c,
        ) async {
          calls.add(c);
          return null;
        });
  });

  test('the card carries the one sign-in being waited on, and who is asking', () async {
    Store.instance.sites = Sites(
      pending: [
        waiting(
          id: 's1',
          name: 'oppX',
          domain: 'oppx.com',
          ago: const Duration(minutes: 1),
        ),
      ],
    );
    await LiveStatus.show(const Notices(sites: 1));

    expect(calls.single.method, 'update');
    final a = calls.single.arguments as Map;
    expect(a['agent'], 'Your Claude agent');
    // One word for the row showing agent, Assentry and site.
    expect(a['agentShort'], 'Claude');

    // With a name of its own, it says which agent as well as which kind.
    LiveStatus.forget();
    calls.clear();
    Store.instance.sites = Sites(
      pending: [
        waiting(
          id: 's1',
          name: 'oppX',
          domain: 'oppx.com',
          label: 'Personal Auth assistant',
          ago: const Duration(minutes: 1),
        ),
      ],
    );
    await LiveStatus.show(const Notices(sites: 1));
    expect(
      (calls.single.arguments as Map)['agent'],
      'Your Claude agent (Personal Auth assistant)',
    );
    expect(a['site'], 'oppX');
    expect(a['domain'], 'oppx.com');
    expect(a['headline'], 'wants to sign in to oppX (oppx.com)');
    expect(a['requestId'], 's1');
    expect(a['more'], 0);
    // Ten minutes from when it was asked, so the card counts down to the same
    // moment the service stops accepting an answer.
    expect(
      a['deadline'] - a['startedAt'],
      askWindow.inMilliseconds,
    );

    // The app refreshes every few seconds; the same news is not sent again.
    await LiveStatus.show(const Notices(sites: 1));
    expect(calls, hasLength(1));
  });

  test('an agent of no known platform is just an agent', () async {
    Store.instance.sites = Sites(
      pending: [
        waiting(
          id: 's1',
          name: 'oppX',
          platform: 'other',
          ago: const Duration(minutes: 1),
        ),
      ],
    );
    await LiveStatus.show(const Notices(sites: 1));
    final a = calls.single.arguments as Map;
    expect(a['agentShort'], 'Agent');
    expect(a['agent'], 'Your agent');
  });

  test('a sign-in that has just arrived rings once, until it goes', () async {
    Store.instance.sites = Sites(
      pending: [waiting(id: 's1', name: 'oppX', ago: Duration.zero)],
    );
    await LiveStatus.show(const Notices(sites: 1));
    await LiveStatus.show(const Notices(sites: 1, count: 1));
    expect(rings, ['start']);
    Store.instance.sites = null;
    await LiveStatus.show(const Notices());
    expect(rings, ['start', 'stop']);
  });

  test('one that has been waiting a while shows without ringing', () async {
    Store.instance.sites = Sites(
      pending: [
        waiting(id: 's1', name: 'oppX', ago: const Duration(minutes: 3)),
      ],
    );
    await LiveStatus.show(const Notices(sites: 1));
    expect(rings, isEmpty);
  });

  test('the oldest goes on the card, since it has least time left', () async {
    Store.instance.sites = Sites(
      pending: [
        waiting(id: 'new', name: 'laterX', ago: const Duration(minutes: 1)),
        waiting(id: 'old', name: 'firstX', ago: const Duration(minutes: 7)),
      ],
    );
    await LiveStatus.show(const Notices(sites: 2));
    final a = calls.last.arguments as Map;
    expect(a['requestId'], 'old');
    expect(a['headline'], 'wants to sign in to firstX');
    // The other one is counted, not spelled out.
    expect(a['more'], 1);
  });

  test('one that can no longer be answered is not shown', () async {
    Store.instance.sites = Sites(
      pending: [
        waiting(id: 'gone', name: 'oppX', ago: const Duration(minutes: 11)),
      ],
    );
    await LiveStatus.show(const Notices(sites: 1));
    // Nothing is put up, and anything a push left there is taken down, once.
    await LiveStatus.show(const Notices(sites: 1));
    expect(calls.map((c) => c.method), ['end']);
  });

  test('the card goes when the sign-in does', () async {
    Store.instance.sites = Sites(
      pending: [waiting(id: 's1', name: 'oppX', ago: const Duration(minutes: 1))],
    );
    await LiveStatus.show(const Notices(sites: 1));
    expect(calls.last.method, 'update');

    Store.instance.sites = const Sites();
    await LiveStatus.show(const Notices());
    expect(calls.last.method, 'end');
  });

  test('a site with no domain still reads properly', () async {
    Store.instance.sites = Sites(
      pending: [waiting(id: 's1', name: 'oppX', ago: const Duration(minutes: 1))],
    );
    await LiveStatus.show(const Notices(sites: 1));
    final a = calls.single.arguments as Map;
    expect(a['domain'], '');
    expect(a['headline'], 'wants to sign in to oppX');
  });

  test('a permission that is missing gets the card too', () async {
    Store.instance.sites = const Sites();
    await LiveStatus.show(
      Notices(
        permissions: [
          PermissionAsk(
            id: 'p1',
            agent: Agent(id: 'a1', platform: 'claude', createdAt: DateTime(2026)),
            siteName: 'oppX',
            siteDomain: 'oppx.com',
            requestedAt: DateTime.now(),
          ),
        ],
      ),
    );
    final a = calls.single.arguments as Map;
    expect(a['requestId'], 'p1');
    expect(a['ask'], 'setup');
    expect(a['headline'], 'needs permission for oppX (oppx.com)');
  });

  test('a card a push put up is left alone until both lists are in', () async {
    Store.instance.sites = const Sites();
    Store.instance.noticesKnown = false;
    await LiveStatus.show(const Notices());
    expect(calls, isEmpty);
  });
}
