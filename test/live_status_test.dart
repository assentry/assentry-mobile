import 'package:assentry/data/live.dart';
import 'package:assentry/data/models.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final calls = <MethodCall>[];
  setUp(() {
    calls.clear();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('io.assentry.app/live'), (
          c,
        ) async {
          calls.add(c);
          return null;
        });
  });

  test('the phone status area shows what is waiting, in the Overview wording, and goes away when nothing is', () async {
    await LiveStatus.show(const Notices(sites: 1));
    expect(calls.single.method, 'update');
    expect(calls.single.arguments, {
      'total': 1,
      'lines': ['1 site is waiting for you'],
      'opens': 'activity',
    });

    // The app refreshes often; the same news is not sent again.
    await LiveStatus.show(const Notices(sites: 1));
    expect(calls, hasLength(1));

    await LiveStatus.show(const Notices(sites: 2, count: 1));
    expect(calls.last.arguments, {
      'total': 3,
      'lines': ['2 sites are waiting for you', '1 detail needs your attention'],
      'opens': 'activity',
    });

    await LiveStatus.show(const Notices(count: 2));
    expect((calls.last.arguments as Map)['opens'], 'profile');

    await LiveStatus.show(const Notices());
    expect(calls.last.method, 'end');
  });

  test('an agent waiting for a permission shows there too, first, and opens the home page', () async {
    final ask = PermissionAsk(
      id: 'pr1',
      agent: Agent(id: 'a1', platform: 'claude', createdAt: DateTime(2026)),
      siteName: 'oppX',
      siteDomain: 'oppx.app',
    );
    await LiveStatus.show(Notices(permissions: [ask]));
    expect(calls.last.arguments, {
      'total': 1,
      'lines': ['1 agent needs your permission'],
      'opens': 'overview',
    });
    await LiveStatus.show(Notices(sites: 1, permissions: [ask, ask]));
    expect(calls.last.arguments, {
      'total': 3,
      'lines': ['2 agents need your permission', '1 site is waiting for you'],
      'opens': 'overview',
    });
    await LiveStatus.show(const Notices());
    expect(calls.last.method, 'end');
  });
}
