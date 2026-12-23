import 'package:assentry/data/net.dart';
import 'package:http/testing.dart';
import 'package:http/http.dart' as http;

import 'dart:convert';

import 'package:assentry/core/theme.dart';
import 'package:assentry/data/auth.dart';
import 'package:assentry/data/models.dart';
import 'package:assentry/data/settings.dart';
import 'package:assentry/data/store.dart';
import 'package:assentry/screens/activity/activity_screen.dart';
import 'package:assentry/screens/agents/agents_screen.dart';
import 'package:assentry/screens/overview/active_activities.dart';
import 'package:assentry/screens/overview/overview_screen.dart';
import 'package:assentry/screens/profile/add_detail_sheet.dart';
import 'package:assentry/screens/profile/profile_screen.dart';
import 'package:assentry/ui/nav.dart';
import 'package:assentry/ui/template/app_shell.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:assentry/screens/auth/auth_screens.dart';
import 'package:assentry/ui/activity_label.dart';
import 'package:assentry/ui/brand.dart';
import 'package:assentry/screens/call/request_screen.dart';
import 'package:assentry/screens/notifications/notifications_screen.dart';
import 'package:assentry/data/action_log.dart';
import 'package:assentry/ui/toast.dart';
import 'package:assentry/ui/log_row.dart';
import 'package:assentry/ui/sheets.dart';
import 'package:assentry/ui/swipe_panels.dart';
import 'package:assentry/ui/widgets.dart';
import 'package:assentry/ui/template/menu_sheet.dart';
import 'package:assentry/ui/theme_tiles.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Sample data in the API's own shapes.
void fill() {
  final now = DateTime.now().toUtc();
  String ago(int m) => now.subtract(Duration(minutes: m)).toIso8601String();
  final s = Store.instance;
  s.agents = [
    Agent.fromJson({
      'id': 'a1',
      'platform': 'claude',
      'label': null,
      'createdAt': ago(3000),
      'revokedAt': null,
    }),
    Agent.fromJson({
      'id': 'a2',
      'platform': 'chatgpt',
      'label': 'Work assistant with a long name',
      'createdAt': ago(9000),
      'revokedAt': ago(100),
    }),
  ];
  s.grants = [
    Grant.fromJson({
      'id': 'g1',
      'agentId': 'a1',
      'consentedFields': ['name', 'email'],
      'expiresAt': now.add(const Duration(minutes: 30)).toIso8601String(),
      'revokedAt': null,
      'createdAt': ago(30),
    }),
    Grant.fromJson({
      'id': 'g2',
      'agentId': 'a1',
      'consentedFields': ['phone_number'],
      'expiresAt': ago(10),
      'revokedAt': null,
      'createdAt': ago(80),
    }),
  ];
  s.logs = [
    for (var i = 0; i < 8; i++)
      AuditLog.fromJson({
        'id': 'l$i',
        'action': i.isEven ? 'sign_in' : 'grant_created',
        'result': i == 3 ? 'denied' : 'allowed',
        'reason': i == 3 ? 'site not allowed by the person' : null,
        'createdAt': ago(i * 700),
        'partner': i.isEven ? {'name': 'Demo Shop'} : null,
      }),
  ];
  s.notices = Notices.fromJson({'count': 2, 'sites': 1});
  s.sites = Sites.fromJson({
    'pending': [
      {
        'id': 's1',
        'site': {'name': 'Demo Shop', 'domain': 'demo-shop.localhost'},
        'agent': {'id': 'a1', 'label': null, 'platform': 'claude'},
        'asksFor': [
          {'label': 'Email', 'required': true},
          {'label': 'Phone number', 'required': false},
        ],
        'requestedAt': ago(4),
        'allowedAt': null,
      },
    ],
    'allowed': [
      {
        'id': 's2',
        'site': {
          'name': 'Bookings Unlimited International',
          'domain': 'bookings.example.com',
        },
        'agent': null,
        'asksFor': [],
        'requestedAt': ago(5000),
        'allowedAt': ago(4900),
      },
    ],
  });
  s.signIns = [
    SignIn.fromJson({
      'id': 'si1',
      'site': {
        'name': 'Bookings Unlimited International',
        'domain': 'bookings.example.com',
      },
      'agent': {'id': 'a1', 'label': null, 'platform': 'claude'},
      'signedInAt': ago(60),
      'endedAt': null,
      'active': true,
    }),
  ];
  final standard = [
    {'key': 'name', 'label': 'Full name', 'type': 'text'},
    {'key': 'email', 'label': 'Email', 'type': 'email'},
    {'key': 'phone_number', 'label': 'Phone number', 'type': 'phone'},
    {'key': 'birthdate', 'label': 'Date of birth', 'type': 'date'},
    {'key': 'address', 'label': 'Address', 'type': 'address'},
    {'key': 'country', 'label': 'Country', 'type': 'country'},
  ];
  s.standardFields = standard.map(FieldDescription.fromJson).toList();
  s.profile = ProfileData.fromJson({
    'standard': standard,
    'custom': [
      {
        'key': 'my:licence',
        'label': 'Driving licence category',
        'type': 'choice',
        'options': ['A', 'B', 'C1'],
      },
      {
        'key': 'my:cv',
        'label': 'CV',
        'type': 'file',
        'file': {
          'contentTypes': ['application/pdf'],
          'maxBytes': 5242880,
        },
      },
    ],
    'siteDetails': [
      {
        'key': 'site:s2:member_no',
        'label': 'Membership number',
        'type': 'text',
        'site': {
          'id': 'p1',
          'name': 'Bookings Unlimited International',
          'domain': 'bookings.example.com',
        },
        'required': true,
      },
    ],
    'requests': [
      {
        'id': 'r1',
        'key': 'phone_number',
        'label': 'Phone number',
        'type': 'phone',
        'required': true,
        'site': {
          'id': 'p2',
          'name': 'Demo Shop',
          'domain': 'demo-shop.localhost',
        },
        'action': 'fill',
      },
    ],
    'values': {
      'name': {
        'value': 'Ada Lovelace',
        'source': 'person',
        'status': 'confirmed',
        'updatedAt': ago(5),
      },
      'email': {
        'value': 'ada@example.com',
        'source': 'person',
        'status': 'confirmed',
        'updatedAt': ago(5),
      },
      'country': {
        'value': 'GB',
        'source': 'agent',
        'status': 'suggested',
        'updatedAt': ago(5),
      },
      'address': {
        'value': {
          'street_address': '1 High Street',
          'locality': 'London',
          'postal_code': 'N1 1AA',
          'country': 'GB',
        },
        'source': 'person',
        'status': 'held',
        'updatedAt': ago(5),
      },
      'my:cv': {
        'value': {
          'fileId': 'f1',
          'filename': 'cv.pdf',
          'contentType': 'application/pdf',
          'size': 120000,
        },
        'source': 'person',
        'status': 'held',
        'updatedAt': ago(5),
      },
    },
    'settings': {'agentAutoFill': false},
    'emailVerification': {'email': 'ada@example.com', 'verified': false},
  });
}

Widget app(Widget home) =>
    MaterialApp(navigatorKey: Nav.root, theme: buildTheme(), home: home);

void main() {
  setUpAll(() async {
    GoogleFonts.config.allowRuntimeFetching = false;
    SharedPreferences.setMockInitialValues({});
    await Settings.instance.load();
    Auth.instance.person = const Person(
      id: 'u1',
      email: 'ada@example.com',
      name: 'Ada Lovelace',
    );
    fill();
  });

  // The Needs you stack keeps what it has been told outside any one page, so
  // each test starts it afresh.
  setUp(() {
    needsYouCleared.value = const {};
    needsYouOpen.value = false;
  });

  // The smallest current phone, with text at 130%.
  Future<void> small(WidgetTester t) async {
    t.view.physicalSize = const Size(320 * 3, 640 * 3);
    t.view.devicePixelRatio = 3;
    t.platformDispatcher.textScaleFactorTestValue = 1.3;
    addTearDown(t.view.reset);
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
  }

  for (final palette in Palette.all) {
    testWidgets('every tab draws without overflowing in ${palette.name}', (
      t,
    ) async {
      await small(t);
      GT.current = palette;
      Nav.reset();
      await t.pumpWidget(
        app(
          const AppShell(
            tabs: [
              OverviewScreen(),
              ProfileScreen(),
              AgentsScreen(),
              ActivityScreen(),
            ],
          ),
        ),
      );
      await t.pump(const Duration(milliseconds: 300));
      for (final tab in [Nav.overview, Nav.profile, Nav.agents, Nav.activity]) {
        Nav.goTab(tab);
        await t.pump(const Duration(milliseconds: 300));
        expect(
          t.takeException(),
          isNull,
          reason: 'tab $tab in ${palette.name}',
        );
      }
      Nav.activityTab.value = 1;
      await t.pump(const Duration(milliseconds: 300));
      expect(t.takeException(), isNull);
      Nav.activityTab.value = 0;
    });
  }

  testWidgets('the Needs you card shows what is waiting and goes there', (
    t,
  ) async {
    GT.current = Palette.navy;
    Nav.reset();
    await t.pumpWidget(
      app(
        const AppShell(
          tabs: [
            OverviewScreen(),
            ProfileScreen(),
            AgentsScreen(),
            ActivityScreen(),
          ],
        ),
      ),
    );
    await t.pump(const Duration(milliseconds: 300));
    expect(find.text('1 site is waiting for you'), findsOneWidget);
    expect(find.text('2 details need your attention'), findsOneWidget);
    await t.tap(find.text('1 site is waiting for you'));
    await t.pump(const Duration(milliseconds: 300));
    expect(Nav.tab.value, Nav.activity);
    expect(find.textContaining('wants to sign in to Demo Shop'), findsWidgets);
  });

  testWidgets(
    'an agent whose permission ran out is in Needs you; its screen offers Renew, and Not now declines',
    (t) async {
      GT.current = Palette.navy;
      Nav.reset();
      final expired = {
        'id': 'g2',
        'agentId': 'a1',
        'consentedFields': ['phone_number'],
        'expiresAt': DateTime.now()
            .toUtc()
            .subtract(const Duration(minutes: 10))
            .toIso8601String(),
        'revokedAt': null,
        'createdAt': DateTime.now().toUtc().toIso8601String(),
      };
      var waiting = true;
      final posted = <String>[];
      Map<String, dynamic> notices() => {
        'count': 2,
        'sites': 1,
        'permissions': [
          if (waiting)
            {
              'id': 'pr1',
              'agent': {'id': 'a1', 'platform': 'claude', 'label': null},
              'site': {'name': 'Demo Shop', 'domain': 'shop.example.com'},
              'grant': expired,
            },
        ],
      };
      Net.client = MockClient((req) async {
        if (req.method == 'POST') {
          posted.add(req.url.path);
          waiting = false;
          return http.Response('{"ok": true}', 200);
        }
        if (req.url.path.endsWith('/me/notices')) {
          return http.Response(jsonEncode(notices()), 200);
        }
        return http.Response('{"error": "not here"}', 500);
      });
      addTearDown(() {
        Net.client = http.Client();
        Store.instance.notices = Notices.fromJson({'count': 2, 'sites': 1});
      });
      Store.instance.notices = Notices.fromJson(notices());

      await t.pumpWidget(
        app(
          const AppShell(
            tabs: [
              OverviewScreen(),
              ProfileScreen(),
              AgentsScreen(),
              ActivityScreen(),
            ],
          ),
        ),
      );
      await t.pump(const Duration(milliseconds: 300));
      expect(find.text('Claude needs its permission renewed'), findsOneWidget);

      await t.tap(find.text('Claude needs its permission renewed'));
      await t.pump(const Duration(milliseconds: 300));
      await t.pump(const Duration(milliseconds: 300));
      expect(find.text('needs its permission renewed'), findsOneWidget);
      expect(find.text('Signing in to Demo Shop'), findsOneWidget);
      expect(find.text('Renew'), findsOneWidget);

      await t.tap(find.text('Not now'));
      await t.pump(const Duration(milliseconds: 300));
      await t.pump(const Duration(milliseconds: 300));
      expect(posted, ['/me/permission-requests/pr1/decline']);
      await t.pump(const Duration(seconds: 3));
      expect(find.text('Claude needs its permission renewed'), findsNothing);
    },
  );

  testWidgets(
    'swiping the Activity page switches between Sign-ins and Other activity',
    (t) async {
      GT.current = Palette.navy;
      Nav.reset();
      Nav.activityTab.value = 0;
      addTearDown(() => Nav.activityTab.value = 0);
      await t.pumpWidget(app(const ActivityScreen()));
      await t.pump(const Duration(milliseconds: 300));

      await t.fling(find.byType(ActivityScreen), const Offset(-300, 0), 1000);
      await t.pumpAndSettle();
      expect(Nav.activityTab.value, 1);
      await t.fling(find.byType(ActivityScreen), const Offset(300, 0), 1000);
      await t.pumpAndSettle();
      expect(Nav.activityTab.value, 0);
      // A slow drag isn't a swipe.
      await t.drag(find.byType(ActivityScreen), const Offset(-40, 0));
      await t.pumpAndSettle();
      expect(Nav.activityTab.value, 0);
    },
  );

  test('signing in to a site has its own icon, not the approval one', () {
    expect(activityIcon('sign_in_collected'), Icons.how_to_reg_rounded);
    expect(activityIcon('sign_in_approved'), isNot(Icons.how_to_reg_rounded));
  });

  testWidgets(
    'a revoked agent has reactivate and delete icons by its name, which ask first',
    (t) async {
      GT.current = Palette.navy;
      Nav.reset();
      final posted = <String>[];
      Net.client = MockClient((req) async {
        if (req.method == 'POST') {
          posted.add(req.url.path);
          return http.Response('{"agent": {}, "reconnect": false}', 200);
        }
        return http.Response('{"error": "not here"}', 500);
      });
      addTearDown(() => Net.client = http.Client());
      await t.pumpWidget(app(const AgentsScreen()));
      await t.pump(const Duration(milliseconds: 300));

      // Active agents show revoke; the revoked one shows reactivate instead.
      expect(find.byTooltip('Revoke agent'), findsWidgets);
      expect(find.byTooltip('Reactivate agent'), findsOneWidget);
      final icon = t.widget<Icon>(
        find.descendant(
          of: find.byTooltip('Reactivate agent'),
          matching: find.byType(Icon),
        ),
      );
      expect(icon.icon, Icons.restart_alt_rounded);
      expect(icon.color, GT.success);

      // Delete is a bin just to the right of it, only on the revoked agent; it
      // asks first.
      expect(find.byTooltip('Delete agent'), findsOneWidget);
      expect(
        t.getCenter(find.byTooltip('Delete agent')).dx,
        greaterThan(t.getCenter(find.byTooltip('Reactivate agent')).dx),
      );
      expect(
        t.getCenter(find.byTooltip('Delete agent')).dy,
        closeTo(t.getCenter(find.byTooltip('Reactivate agent')).dy, 1),
      );
      await t.tap(find.byTooltip('Delete agent'));
      await t.pumpAndSettle();
      expect(find.text('Delete this agent?'), findsOneWidget);
      await t.tap(find.text('Cancel'));
      await t.pumpAndSettle();
      expect(posted, isEmpty);

      await t.tap(find.byTooltip('Reactivate agent'));
      await t.pumpAndSettle();
      expect(
        find.text('Reactivate Work assistant with a long name?'),
        findsOneWidget,
      );
      await t.tap(find.text('Reactivate'));
      await t.pumpAndSettle();
      expect(posted, ['/agents/a2/reactivate']);
      await t.pump(const Duration(seconds: 4));
    },
  );

  testWidgets(
    'each granted detail ends with a mark for active, expired or revoked',
    (t) async {
      GT.current = Palette.navy;
      Net.client = MockClient((_) async => http.Response('{"logs": []}', 200));
      addTearDown(() => Net.client = http.Client());
      final now = DateTime.now().toUtc();
      Grant grant({String? expires, String? revoked}) => Grant.fromJson({
        'id': 'gx',
        'agentId': 'a1',
        'consentedFields': ['email'],
        'expiresAt':
            expires ?? now.add(const Duration(hours: 1)).toIso8601String(),
        'revokedAt': revoked,
        'createdAt': now.toIso8601String(),
      });
      final past = now.subtract(const Duration(minutes: 5)).toIso8601String();
      for (final (g, icon) in [
        (grant(), Icons.check_circle_rounded),
        (grant(expires: past), Icons.timer_off_outlined),
        (grant(revoked: past), Icons.block_rounded),
      ]) {
        await t.pumpWidget(
          app(
            Scaffold(
              body: ListView(
                children: [
                  PermissionRow(
                    key: UniqueKey(),
                    grant: g,
                    agent: Store.instance.agents!.first,
                  ),
                ],
              ),
            ),
          ),
        );
        await t.tap(find.byType(PermissionRow));
        await t.pumpAndSettle();
        await t.tap(find.text('Granted permission'));
        await t.pumpAndSettle();
        final line = find
            .ancestor(of: find.text('Email'), matching: find.byType(Row))
            .first;
        expect(
          find.descendant(of: line, matching: find.byIcon(icon)),
          findsOneWidget,
          reason: g.status,
        );
      }
    },
  );

  testWidgets('a long permission history scrolls on its own, not the page', (
    t,
  ) async {
    GT.current = Palette.navy;
    final now = DateTime.now().toUtc();
    Net.client = MockClient(
      (req) async => http.Response(
        jsonEncode({
          'logs': [
            for (var i = 0; i < 30; i++)
              {
                'id': 'h$i',
                'action': 'sign_in_collected',
                'result': 'allowed',
                'reason': 'ok',
                'createdAt': now
                    .subtract(Duration(minutes: i))
                    .toIso8601String(),
                'grantId': 'g1',
                'metadata': {},
              },
          ],
        }),
        200,
      ),
    );
    addTearDown(() => Net.client = http.Client());
    final page = ScrollController();
    await t.pumpWidget(
      app(
        Scaffold(
          body: ListView(
            controller: page,
            children: [
              PermissionRow(
                grant: Store.instance.grants!.first,
                agent: Store.instance.agents!.first,
              ),
              const SizedBox(height: 1200),
            ],
          ),
        ),
      ),
    );
    await t.tap(find.byType(PermissionRow));
    await t.pumpAndSettle();

    final history = find.descendant(
      of: find.byType(PermissionRow),
      matching: find.byType(SingleChildScrollView),
    );
    // It grows down to the bottom of the page's scrolling area (where Connect an
    // agent starts) and no further.
    final pageBottom = t.getBottomLeft(find.byType(ListView)).dy;
    final historyBottom = t.getBottomLeft(history).dy;
    expect(historyBottom, lessThanOrEqualTo(pageBottom));
    expect(historyBottom, greaterThan(pageBottom - 20));
    await t.drag(history, const Offset(0, -150));
    await t.pumpAndSettle();
    // It scrolls without a scroll bar.
    expect(
      find.descendant(
        of: find.byType(PermissionRow),
        matching: find.byType(Scrollbar),
      ),
      findsNothing,
    );
    final inner = t.widget<SingleChildScrollView>(history).controller!;
    expect(inner.offset, greaterThan(0));
    expect(page.offset, 0);
  });

  testWidgets(
    'Agents: one permission per agent, tapped to update it and see its history; Connect an agent stays put',
    (t) async {
      Nav.reset();
      fill();
      // Enough agents that the list scrolls.
      Store.instance.agents = [
        ...Store.instance.agents!,
        for (var i = 0; i < 12; i++)
          Agent.fromJson({
            'id': 'x$i',
            'platform': 'other',
            'label': 'Helper $i',
            'createdAt': DateTime.now().toUtc().toIso8601String(),
            'revokedAt': null,
          }),
      ];
      t.view.physicalSize = const Size(393 * 3, 852 * 3);
      t.view.devicePixelRatio = 3;
      addTearDown(t.view.reset);
      await t.pumpWidget(
        app(
          const AppShell(
            tabs: [
              OverviewScreen(),
              ProfileScreen(),
              AgentsScreen(),
              ActivityScreen(),
            ],
          ),
        ),
      );
      await t.pump(const Duration(milliseconds: 300));
      Nav.goTab(Nav.agents);
      await t.pumpAndSettle();
      expect(find.textContaining('Open an agent to grant'), findsNothing);

      // A fake server answers the permission's history.
      final asked = <String>[];
      Net.client = MockClient((req) async {
        asked.add(req.url.toString());
        if (req.url.path == '/audit') {
          final now = DateTime.now().toUtc();
          return http.Response(
            jsonEncode({
              'logs': [
                {
                  'id': 'h1',
                  'action': 'grant_updated',
                  'result': 'allowed',
                  'reason': 'ok',
                  'createdAt': now.toIso8601String(),
                  'grantId': 'g1',
                  'metadata': {
                    'consentedFields': ['name', 'email'],
                    'expiresAt': now
                        .add(const Duration(minutes: 30))
                        .toIso8601String(),
                    'renewed': false,
                  },
                },
                {
                  'id': 'h2',
                  'action': 'grant_created',
                  'result': 'allowed',
                  'reason': 'ok',
                  'createdAt': now
                      .subtract(const Duration(minutes: 30))
                      .toIso8601String(),
                  'grantId': 'g1',
                  'metadata': {},
                },
              ],
            }),
            200,
          );
        }
        return http.Response('{}', 404);
      });
      addTearDown(() => Net.client = http.Client());

      // Tapping drops down in place, not a new page: its one permission (the active
      // one; the expired one isn't listed beside it) and no Add permission.
      await t.tap(find.text('Claude'));
      await t.pumpAndSettle();
      expect(find.byType(PermissionRow), findsOneWidget);
      expect(find.textContaining('Until '), findsOneWidget);
      // The count of details it holds, on the permission and on the agent's line.
      expect(find.text('2 details'), findsOneWidget);
      // Only the count: the names would swamp the screen as a permission grows.
      expect(find.textContaining(', Email'), findsNothing);
      expect(find.text('Claude · 2 details'), findsOneWidget);
      expect(find.text('Helper 0'), findsOneWidget);
      expect(find.text('Other · no permission'), findsWidgets);
      expect(find.text('Add permission'), findsNothing);
      // Revoking is a small icon by each active agent's name, not a button.
      expect(find.widgetWithText(Button, 'Revoke agent'), findsNothing);
      expect(find.byTooltip('Revoke agent'), findsWidgets);

      // Tapping the permission: Update and Revoke, then its history.
      // Its history was read ahead when the agent opened: tapping the permission
      // shows it in the very next frame, with no spinner.
      await t.tap(find.byType(PermissionRow));
      await t.pump();
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(find.text('Permission granted'), findsOneWidget);
      await t.pumpAndSettle();
      expect(asked.first, contains('/audit?grantId=g1'));
      // A pencil on the permission's line, not buttons.
      expect(find.byTooltip('Edit permission'), findsOneWidget);
      expect(find.widgetWithText(Button, 'Edit permission'), findsNothing);
      expect(find.widgetWithText(Button, 'Update'), findsNothing);
      expect(find.widgetWithText(Button, 'Revoke'), findsNothing);
      expect(find.text('History'), findsOneWidget);
      expect(find.text('Permission updated'), findsOneWidget);
      expect(find.text('Permission granted'), findsOneWidget);

      // History | Granted permission on one line; the open one has an indicator bar.
      // The open one has the indicator bar under it; the other's is clear.
      bool underlined(String text) =>
          ((t
                          .widget<AnimatedContainer>(
                            find.byKey(ValueKey('indicator $text')),
                          )
                          .decoration
                      as BoxDecoration?)
                  ?.color ==
              GT.brand) &&
          t.widget<Text>(find.text(text)).style?.decoration !=
              TextDecoration.underline;
      expect(find.text('|'), findsOneWidget);
      // Granted permission sits on the far right, History on the left.
      final rowRight = t.getTopRight(find.byType(PermissionRow).first).dx;
      expect(
        t.getTopRight(find.text('Granted permission')).dx,
        closeTo(rowRight, 1),
      );
      // The pipe is midway between the end of one name and the start of the other.
      final gapMiddle =
          (t.getTopRight(find.text('History')).dx +
              t.getTopLeft(find.text('Granted permission')).dx) /
          2;
      expect(t.getCenter(find.text('|')).dx, closeTo(gapMiddle, 1));
      expect(underlined('History'), isTrue);
      expect(underlined('Granted permission'), isFalse);
      expect(find.text('Full name'), findsNothing);

      // Swiping the history shows what the permission grants, by name, in a card
      // the same height: a shorter list doesn't shrink it.
      final panels = find.descendant(
        of: find.byType(PermissionRow).first,
        matching: find.byType(SwipePanels),
      );
      final historyHeight = t.getSize(panels).height;
      await t.fling(
        find.text('Permission granted'),
        const Offset(-300, 0),
        1000,
      );
      await t.pumpAndSettle();
      expect(underlined('Granted permission'), isTrue);
      expect(underlined('History'), isFalse);
      expect(find.text('Full name'), findsOneWidget);
      expect(find.text('Email'), findsOneWidget);
      expect(find.text('Permission granted'), findsNothing);
      expect(t.getSize(panels).height, closeTo(historyHeight, 1));

      // Tapping a name opens its panel too.
      await t.tap(find.text('History'));
      await t.pumpAndSettle();
      expect(underlined('History'), isTrue);
      expect(find.text('Permission granted'), findsOneWidget);

      // Its menu: Update permission and Revoke permission.
      await t.tap(find.byTooltip('Edit permission'));
      await t.pumpAndSettle();
      expect(find.text('Update permission'), findsOneWidget);
      expect(find.text('Revoke permission'), findsOneWidget);
      // Revoke permission asks first.
      await t.tap(find.text('Revoke permission'));
      await t.pumpAndSettle();
      expect(find.text('Revoke this permission?'), findsOneWidget);
      await t.tap(find.text('Cancel'));
      await t.pumpAndSettle();

      // Update permission opens the sheet with its details already chosen.
      await t.tap(find.byTooltip('Edit permission'));
      await t.pumpAndSettle();
      await t.tap(find.text('Update permission'));
      await t.pumpAndSettle();
      expect(find.text('Update permission'), findsWidgets);
      expect(find.text('For Claude'), findsOneWidget);
      expect(find.text('GRANT PERMISSION'), findsNothing);
      await t.tapAt(const Offset(200, 60));
      await t.pumpAndSettle();

      // The revoke icon by Claude's name asks first.
      await t.tap(find.byTooltip('Revoke agent').first);
      await t.pumpAndSettle();
      expect(find.text('Revoke Claude?'), findsOneWidget);
      await t.tap(find.text('Cancel'));
      await t.pumpAndSettle();

      // A revoked agent offers no setting up, and no Delete button (its bin is an
      // icon by its name).
      await t.tap(find.text('Work assistant with a long name'));
      await t.pumpAndSettle();
      expect(find.widgetWithText(Button, 'Delete agent'), findsNothing);
      expect(find.text('Set up a permission'), findsNothing);
      await t.tap(find.text('Work assistant with a long name'));
      await t.pumpAndSettle();

      // An agent that never had a permission offers to set one up.
      await t.tap(find.text('Helper 0'));
      await t.pumpAndSettle();
      expect(find.text('Set up a permission'), findsOneWidget);
      await t.tap(find.text('Helper 0'));
      await t.pumpAndSettle();

      // Tapping again closes it.
      await t.tap(find.text('Claude'));
      await t.pumpAndSettle();
      expect(find.byType(PermissionRow), findsNothing);

      // Connect an agent stays on screen while the list scrolls.
      final button = find.widgetWithText(Button, 'Connect an agent');
      final at = t.getTopLeft(button);
      await t.drag(find.text('Helper 3'), const Offset(0, -500));
      await t.pumpAndSettle();
      expect(t.getTopLeft(button), at);
      expect(t.takeException(), isNull);
      fill();
    },
  );

  testWidgets('an opened agent fits the smallest phone with large text', (
    t,
  ) async {
    Nav.reset();
    await small(t);
    await t.pumpWidget(
      app(
        const AppShell(
          tabs: [
            OverviewScreen(),
            ProfileScreen(),
            AgentsScreen(),
            ActivityScreen(),
          ],
        ),
      ),
    );
    await t.pump(const Duration(milliseconds: 300));
    Nav.goTab(Nav.agents);
    await t.pumpAndSettle();
    Net.client = MockClient((_) async => http.Response('{"logs": []}', 200));
    addTearDown(() => Net.client = http.Client());
    await t.tap(find.text('Claude'));
    await t.pumpAndSettle();
    await t.tap(find.byType(PermissionRow));
    await t.pumpAndSettle();
    expect(find.byTooltip('Edit permission'), findsOneWidget);
    await t.tap(find.byTooltip('Edit permission'));
    await t.pumpAndSettle();
    expect(find.text('Revoke permission'), findsOneWidget);
    expect(find.text('Nothing logged yet.'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('a page never opens twice', (t) async {
    Nav.reset();
    await t.pumpWidget(
      app(
        const AppShell(
          tabs: [
            OverviewScreen(),
            ProfileScreen(),
            AgentsScreen(),
            ActivityScreen(),
          ],
        ),
      ),
    );
    await t.pump(const Duration(milliseconds: 300));
    Nav.goTab(Nav.agents);
    await t.pump(const Duration(milliseconds: 300));
    final ctx = Nav.tabNavigators[Nav.agents].currentContext!;
    Nav.open(ctx, const NotificationsScreen(), id: 'agent:a1');
    Nav.open(ctx, const NotificationsScreen(), id: 'agent:a1');
    await t.pump(const Duration(milliseconds: 600));
    expect(
      Nav.stacks[Nav.agents].names.where((n) => n == 'agent:a1').length,
      1,
    );
    Nav.open(ctx, const NotificationsScreen(), id: 'agent:a1');
    await t.pump(const Duration(milliseconds: 600));
    expect(
      Nav.stacks[Nav.agents].names.where((n) => n == 'agent:a1').length,
      1,
    );
  });

  testWidgets(
    'the Connect an agent sheet fits the list; an AI drops its steps open inside it, never moving the sheet',
    (t) async {
      GT.current = Palette.navy;
      final saved = Store.instance.agents;
      Store.instance.agents = [];
      await t.pumpWidget(
        app(
          Builder(
            builder: (c) => Scaffold(
              body: Center(
                child: TextButton(
                  onPressed: () => ConnectSheet.show(c),
                  child: const Text('open'),
                ),
              ),
            ),
          ),
        ),
      );
      await t.tap(find.text('open'));
      await t.pumpAndSettle();
      Finder shown(String tooltip) => find.byTooltip(tooltip).hitTestable();
      // Only what's on screen counts (the sheet is sized from a hidden copy).
      Finder text(String s) => find.text(s).hitTestable();
      final title = text('Connect an agent');
      final top = t.getTopLeft(title).dy;
      // It fits the closed list: no empty space under the last AI.
      final lastBottom = t.getBottomLeft(text('Other AI')).dy;
      expect(600 - lastBottom, lessThan(60));
      expect(shown('Copy address'), findsNothing);
      expect(text('Connect with Claude'), findsNothing);

      String? open;
      for (final ai in ['ChatGPT', 'Grok', 'Other AI', 'Claude']) {
        // Close the last one first: an open AI pushes the ones below out of view.
        if (open != null) {
          await t.tap(text(open));
          await t.pumpAndSettle();
        }
        await t.tap(text(ai));
        await t.pumpAndSettle();
        open = ai;
        // The sheet never moves: the steps drop down inside it.
        expect(t.getTopLeft(title).dy, top, reason: ai);
        if (ai == 'Claude') {
          final button = text('Connect with Claude');
          expect(button, findsOneWidget);
          expect(shown('Copy address'), findsNothing);
          expect(
            t.getCenter(button).dy,
            greaterThan(t.getCenter(text('Claude')).dy),
          );
        } else {
          // One open at a time, under the AI tapped, and scrolled into view.
          expect(shown('Copy address'), findsOneWidget, reason: ai);
          expect(text('Connect with Claude'), findsNothing);
          expect(
            t.getCenter(shown('Copy address')).dy,
            greaterThan(t.getCenter(text(ai)).dy),
          );
          final arrow = shown('Open $ai');
          expect(arrow, ai == 'Other AI' ? findsNothing : findsOneWidget);
          if (ai != 'Other AI') {
            expect(
              t.getCenter(arrow).dx,
              greaterThan(t.getCenter(shown('Copy address')).dx),
            );
          }
        }
      }
      // Opening another closes the first.
      await t.tap(text('ChatGPT'));
      await t.pumpAndSettle();
      expect(text('Connect with Claude'), findsNothing);
      expect(shown('Copy address'), findsOneWidget);
      // Tapping the open one closes it.
      await t.tap(text('ChatGPT'));
      await t.pumpAndSettle();
      expect(shown('Copy address'), findsNothing);
      expect(t.getTopLeft(title).dy, top);
      expect(t.takeException(), isNull);
      Store.instance.agents = saved;
    },
  );

  testWidgets(
    'tapping a detail puts the cursor where its value is, and tapping away closes it',
    (t) async {
      GT.current = Palette.navy;
      Nav.reset();
      await t.pumpWidget(app(const ProfileScreen()));
      await t.pump(const Duration(milliseconds: 300));
      final row = find.text('Full name');
      await t.ensureVisible(row);
      await t.tap(row);
      await t.pump(const Duration(milliseconds: 300));
      final field = find.byType(EditableText);
      expect(field, findsOneWidget);
      expect(t.widget<EditableText>(field).focusNode.hasFocus, isTrue);
      expect(find.text('Save'), findsNothing);
      expect(find.text('Cancel'), findsNothing);
      // Nothing changed, so tapping away just closes it.
      await t.tapAt(const Offset(5, 300));
      await t.pump(const Duration(milliseconds: 300));
      expect(find.byType(EditableText), findsNothing);
      expect(t.takeException(), isNull);
    },
  );

  testWidgets('theme swatches are filled with their colours', (t) async {
    GT.current = Palette.navy;
    await t.pumpWidget(app(const Scaffold(body: Center(child: ThemeTiles()))));
    await t.pump();
    final halves = find.descendant(
      of: find.byType(ThemeTiles),
      matching: find.byType(ColoredBox),
    );
    expect(halves, findsWidgets);
    for (final e in halves.evaluate()) {
      final size = (e.renderObject! as RenderBox).size;
      expect(
        size.width > 10 && size.height > 20,
        isTrue,
        reason: 'a swatch half is $size',
      );
    }
  });

  testWidgets('loading shows the pulsing A, never a spinner', (t) async {
    GT.current = Palette.navy;
    await t.pumpWidget(app(const Scaffold(body: Skeleton(rows: 3))));
    expect(find.byType(ALoader), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    double scale() => t
        .widget<ScaleTransition>(
          find.descendant(
            of: find.byType(ALoader),
            matching: find.byType(ScaleTransition),
          ),
        )
        .scale
        .value;
    final first = scale();
    await t.pump(const Duration(milliseconds: 450));
    expect(scale(), isNot(closeTo(first, 0.01)));
  });

  testWidgets('Notifications: in the menu, and lists what Assentry sent', (
    t,
  ) async {
    GT.current = Palette.navy;
    final now = DateTime.now().toUtc().toIso8601String();
    var logs = <Map<String, dynamic>>[];
    Net.client = MockClient((req) async {
      if (req.url.path == '/audit' &&
          req.url.queryParameters['action'] == 'reached_you') {
        await Future<void>.delayed(const Duration(milliseconds: 200));
        return http.Response(jsonEncode({'logs': logs}), 200);
      }
      return http.Response('{"error": "not here"}', 500);
    });
    addTearDown(() => Net.client = http.Client());

    await t.pumpWidget(
      app(
        Builder(
          builder: (c) => Scaffold(
            body: Center(
              child: TextButton(
                onPressed: () => MenuSheet.show(c),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    );
    await t.tap(find.text('open'));
    await t.pumpAndSettle();
    expect(find.text('Notifications'), findsOneWidget);

    // Nothing sent or done yet.
    ActionLog.instance.clear();
    await t.pumpWidget(app(const NotificationsScreen()));
    await t.pump(const Duration(milliseconds: 50));
    expect(find.byType(ALoader), findsOneWidget); // while it loads
    await t.pump(const Duration(milliseconds: 300));
    expect(find.textContaining('Nothing yet'), findsOneWidget);

    // A notification and a ring.
    logs = [
      {
        'id': 'n2',
        'action': 'reached_you',
        'result': 'allowed',
        'reason': 'ring',
        'createdAt': now,
        'agent': {'id': 'a1', 'platform': 'claude', 'label': null},
        'metadata': {
          'step': 'ring',
          'kind': 'permission',
          'itemId': 'pr1',
          'about': 'Claude needs its permission renewed',
        },
      },
      {
        'id': 'n1',
        'action': 'reached_you',
        'result': 'allowed',
        'reason': 'notify',
        'createdAt': now,
        'metadata': {
          'step': 'notify',
          'kind': 'site',
          'itemId': 's1',
          'about': 'Claude wants to sign in to Demo Shop',
        },
      },
    ];
    await t.pumpWidget(app(const SizedBox()));
    await t.pumpWidget(app(const NotificationsScreen()));
    await t.pump(const Duration(milliseconds: 300));
    expect(find.text('Claude needs its permission renewed'), findsOneWidget);
    expect(find.textContaining('Rang your phone'), findsOneWidget);
    expect(find.text('Claude wants to sign in to Demo Shop'), findsOneWidget);
    expect(find.textContaining('Notification ·'), findsOneWidget);

    // A server that ignores the filter and sends the whole history: only what
    // reached the person shows.
    logs = [
      ...logs,
      {
        'id': 'x1',
        'action': 'sign_in_collected',
        'result': 'allowed',
        'createdAt': now,
        'metadata': {},
      },
    ];
    await t.pumpWidget(app(const SizedBox()));
    await t.pumpWidget(app(const NotificationsScreen()));
    await t.pump(const Duration(milliseconds: 300));
    expect(find.byType(NotificationRow), findsNWidgets(2));

    // What the person does shows here too, from its toast; a display-only toast
    // (a theme) doesn't.
    Toast.show('Permission renewed');
    Toast.show('Navy theme', log: false);
    await t.pump();
    expect(find.byType(ActionRow), findsOneWidget);
    expect(find.text('Permission renewed'), findsOneWidget);
    expect(find.textContaining('You ·'), findsOneWidget);
    expect(find.text('Navy theme'), findsNothing);
    // Failures aren't changes, so they aren't kept.
    Toast.show("Couldn't save.", error: true);
    await t.pump();
    expect(find.byType(ActionRow), findsOneWidget);
    Toast.hide();
  });

  testWidgets(
    'Notifications are listed one by one, newest first; each clears on its own',
    (t) async {
      GT.current = Palette.navy;
      final now = DateTime.now().toUtc();
      Map<String, Object?> sent(String id, String step, int minsAgo) => {
        'id': id,
        'action': 'reached_you',
        'result': 'allowed',
        'createdAt': now.subtract(Duration(minutes: minsAgo)).toIso8601String(),
        'metadata': {
          'step': step,
          'kind': 'permission',
          'itemId': 'pr1',
          'about': 'Claude needs its permission renewed',
        },
      };
      Net.client = MockClient((req) async {
        if (req.url.path == '/audit') {
          return http.Response(
            jsonEncode({
              'logs': [
                sent('n3', 'ring2', 1),
                sent('n2', 'ring', 4),
                sent('n1', 'notify', 5),
                {
                  'id': 'o1',
                  'action': 'reached_you',
                  'result': 'allowed',
                  'createdAt': now
                      .subtract(const Duration(minutes: 2))
                      .toIso8601String(),
                  'metadata': {
                    'step': 'notify',
                    'kind': 'site',
                    'itemId': 's1',
                    'about': 'Claude wants to sign in to Demo Shop',
                  },
                },
              ],
            }),
            200,
          );
        }
        return http.Response('{"error": "not here"}', 500);
      });
      addTearDown(() => Net.client = http.Client());
      ActionLog.instance.clear();

      await t.pumpWidget(app(const NotificationsScreen()));
      await t.pump(const Duration(milliseconds: 300));
      // Every one of the four stands on its own: nothing is folded away, and
      // there is no stack to open.
      expect(find.byType(NotificationRow), findsNWidgets(4));
      // Both rings are listed: neither is folded into the other.
      expect(find.textContaining('Rang your phone'), findsNWidgets(2));
      expect(find.text('2 more'), findsNothing);
      expect(find.text('Show less'), findsNothing);

      // Swiping one clears only that one; the rest stay.
      await t.drag(find.byType(NotificationRow).first, const Offset(-500, 0));
      await t.pumpAndSettle();
      expect(find.byType(NotificationRow), findsNWidgets(3));
      expect(ActionLog.instance.isCleared('sent:n3'), isTrue);
      for (final id in ['n1', 'n2', 'o1']) {
        expect(ActionLog.instance.isCleared('sent:$id'), isFalse);
      }
      expect(find.text('Claude wants to sign in to Demo Shop'), findsOneWidget);
    },
  );

  testWidgets(
    'Notifications: swipe right to read, left to clear, and Clear all asks first',
    (t) async {
      GT.current = Palette.navy;
      final now = DateTime.now().toUtc();
      Net.client = MockClient((req) async {
        if (req.url.path == '/audit') {
          return http.Response(
            jsonEncode({
              'logs': [
                {
                  'id': 'n1',
                  'action': 'reached_you',
                  'result': 'allowed',
                  'createdAt': now.toIso8601String(),
                  'metadata': {
                    'step': 'notify',
                    'about': 'Claude wants to sign in to Demo Shop',
                  },
                },
              ],
            }),
            200,
          );
        }
        return http.Response('{"error": "not here"}', 500);
      });
      addTearDown(() => Net.client = http.Client());
      ActionLog.instance.clear();
      await ActionLog.instance.add(
        'Permission renewed',
        at: now.subtract(const Duration(minutes: 5)),
      );

      await t.pumpWidget(app(const NotificationsScreen()));
      await t.pump(const Duration(milliseconds: 300));
      expect(find.byType(UnreadDot), findsNWidgets(2));

      // Right: read. The row stays, its dot goes.
      await t.drag(
        find.text('Claude wants to sign in to Demo Shop'),
        const Offset(500, 0),
      );
      await t.pumpAndSettle();
      expect(find.text('Claude wants to sign in to Demo Shop'), findsOneWidget);
      expect(find.byType(UnreadDot), findsOneWidget);

      // Left: cleared, and it stays cleared.
      await t.drag(find.text('Permission renewed'), const Offset(-500, 0));
      await t.pumpAndSettle();
      expect(find.text('Permission renewed'), findsNothing);
      await t.pumpWidget(app(const SizedBox()));
      await t.pumpWidget(app(const NotificationsScreen()));
      await t.pump(const Duration(milliseconds: 300));
      expect(find.text('Permission renewed'), findsNothing);
      expect(find.text('Claude wants to sign in to Demo Shop'), findsOneWidget);

      // Clear all, at the end of the header, asks first.
      await t.tap(find.bySemanticsLabel('Clear all'));
      await t.pumpAndSettle();
      expect(find.text('Clear all notifications?'), findsOneWidget);
      await t.tap(find.widgetWithText(TextButton, 'Clear all').last);
      await t.pumpAndSettle();
      expect(find.text('Claude wants to sign in to Demo Shop'), findsNothing);
      expect(find.textContaining('Nothing yet'), findsOneWidget);
      expect(find.bySemanticsLabel('Clear all'), findsNothing);
      Toast.hide();
    },
  );

  testWidgets('the menu opens with a header band at the top', (t) async {
    await small(t);
    GT.current = Palette.dusk;
    await t.pumpWidget(
      app(
        Builder(
          builder: (c) => Scaffold(
            body: Center(
              child: TextButton(
                onPressed: () => MenuSheet.show(c),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    );
    await t.tap(find.text('open'));
    await t.pumpAndSettle();
    expect(find.text('Ada Lovelace'), findsOneWidget);
    final band = find.byWidgetPredicate(
      (w) => w is Container && w.color == Palette.dusk.band,
    );
    expect(band, findsOneWidget);
    expect(t.getTopLeft(band).dy, 0);
    expect(t.takeException(), isNull);
  });

  testWidgets('picking a theme in the menu keeps the menu open', (t) async {
    GT.current = Palette.navy;
    await t.pumpWidget(
      app(
        Builder(
          builder: (c) => Scaffold(
            body: Center(
              child: TextButton(
                onPressed: () => MenuSheet.show(c),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    );
    await t.tap(find.text('open'));
    await t.pumpAndSettle();
    await t.tap(find.text('Midnight'));
    await t.pumpAndSettle();
    expect(Settings.instance.theme, 'midnight');
    expect(
      find.text('Ada Lovelace'),
      findsOneWidget,
      reason: 'the menu is still open',
    );
    await Settings.instance.setTheme('auto');
  });

  testWidgets('the menu list does not pull away from its header', (t) async {
    GT.current = Palette.navy;
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    await t.pumpWidget(
      app(
        Builder(
          builder: (c) => Scaffold(
            body: Center(
              child: TextButton(
                onPressed: () => MenuSheet.show(c),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    );
    await t.tap(find.text('open'));
    await t.pumpAndSettle();
    final settings = find.text('Settings');
    final before = t.getTopLeft(settings).dy;
    final name = t.getTopLeft(find.text('Ada Lovelace')).dy;
    final gesture = await t.startGesture(
      t.getCenter(find.text('Your profile')),
    );
    for (var i = 0; i < 10; i++) {
      await gesture.moveBy(const Offset(0, 15));
      await t.pump(const Duration(milliseconds: 16));
    }
    expect(
      t.getTopLeft(settings).dy,
      before,
      reason: 'dragging down moved the list',
    );
    expect(
      t.getTopLeft(find.text('Ada Lovelace')).dy,
      name,
      reason: 'the header moved',
    );
    await gesture.up();
    await t.pumpAndSettle();
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets('the log in form is clean and swaps to creating an account', (
    t,
  ) async {
    await small(t);
    GT.current = Palette.navy;
    await t.pumpWidget(app(const AuthScreen(mode: AuthMode.login)));
    await t.pump();
    // No heading: straight to the fields.
    expect(find.text('Welcome back'), findsNothing);
    expect(find.widgetWithText(Button, 'Log in'), findsOneWidget);
    expect(find.text('Sign up'), findsNothing);
    expect(find.text('Name'), findsNothing);
    expect(find.byTooltip('Back'), findsNothing);
    await t.tap(find.textContaining('Create an account', findRichText: true));
    await t.pump();
    expect(find.text('Create your account'), findsNothing);
    expect(find.widgetWithText(Button, 'Create account'), findsOneWidget);
    expect(find.text('Name'), findsOneWidget);
    expect(find.text('At least 8 characters'), findsOneWidget);
    expect(find.text('Privacy'), findsOneWidget);
    final back = find.textContaining(
      'Already have an account',
      findRichText: true,
    );
    await t.ensureVisible(back);
    await t.tap(back);
    await t.pump();
    expect(find.widgetWithText(Button, 'Log in'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('the log in form stays put when the keyboard opens', (t) async {
    // An iPhone 14 Pro sized screen.
    t.view.physicalSize = const Size(393 * 3, 852 * 3);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    GT.current = Palette.navy;
    await t.pumpWidget(app(const AuthScreen(mode: AuthMode.login)));
    await t.pump();
    final before = t.getTopLeft(find.text('Email'));
    // The keyboard opens: 336 points tall.
    t.view.viewInsets = const FakeViewPadding(bottom: 336 * 3);
    await t.pumpAndSettle();
    expect(t.getTopLeft(find.text('Email')), before);
    t.view.resetViewInsets();
    await t.pumpAndSettle();
    expect(t.getTopLeft(find.text('Email')), before);
    expect(t.takeException(), isNull);
  });

  testWidgets(
    'the sign-in form checks each field and says what is wrong under it',
    (t) async {
      await small(t);
      GT.current = Palette.navy;
      await t.pumpWidget(app(const AuthScreen(mode: AuthMode.login)));
      await t.pump();
      final logIn = find.widgetWithText(Button, 'Log in');
      await t.ensureVisible(logIn);
      await t.tap(logIn);
      await t.pump();
      expect(find.text('Enter your email address.'), findsOneWidget);
      expect(find.text('Enter your password.'), findsOneWidget);
      await t.enterText(find.byType(TextField).at(0), 'not-an-email');
      await t.pump();
      expect(
        find.text('Enter a valid email address, like you@example.com.'),
        findsOneWidget,
      );
      await t.enterText(find.byType(TextField).at(0), 'me@example.com');
      await t.pump();
      expect(find.textContaining('email address'), findsNothing);
      expect(find.text('Enter your password.'), findsOneWidget);

      final swap = find.textContaining('Create an account', findRichText: true);
      await t.ensureVisible(swap);
      await t.tap(swap);
      await t.pump();
      expect(find.text('Enter your password.'), findsNothing);
      await t.enterText(find.byType(TextField).at(1), 'me@example.com');
      await t.enterText(find.byType(TextField).at(2), 'short');
      final create = find.widgetWithText(Button, 'Create account');
      await t.ensureVisible(create);
      await t.tap(create);
      await t.pump();
      expect(find.text('Use at least 8 characters.'), findsOneWidget);
      expect(find.text('Enter your name.'), findsOneWidget);
      await t.enterText(find.byType(TextField).at(0), 'Ada');
      await t.pump();
      expect(find.text('Enter your name.'), findsNothing);
      expect(t.takeException(), isNull);
    },
  );

  testWidgets('a date is picked from a bottom sheet with a wheel', (t) async {
    await small(t);
    ({DateTime? date})? got;
    await t.pumpWidget(
      app(
        Builder(
          builder: (c) => TextButton(
            onPressed: () async => got = await pickDate(
              c,
              title: 'Date of birth',
              initial: DateTime(1991, 4, 12),
            ),
            child: const Text('open'),
          ),
        ),
      ),
    );
    await t.tap(find.text('open'));
    await t.pumpAndSettle();
    expect(find.byType(CupertinoDatePicker), findsOneWidget);
    expect(find.byType(DatePickerDialog), findsNothing);
    expect(find.text('Date of birth'), findsOneWidget);
    await t.tap(find.text('Done'));
    await t.pumpAndSettle();
    expect(got?.date, DateTime(1991, 4, 12));

    await t.tap(find.text('open'));
    await t.pumpAndSettle();
    await t.tap(find.text('Clear'));
    await t.pumpAndSettle();
    expect(got, isNotNull);
    expect(got!.date, isNull);
    expect(t.takeException(), isNull);
  });

  testWidgets(
    'Add a detail opens as a bottom sheet with the name ready to type',
    (t) async {
      await small(t);
      await t.pumpWidget(
        app(
          Builder(
            builder: (c) => TextButton(
              onPressed: () => AddDetailSheet.show(c),
              child: const Text('open'),
            ),
          ),
        ),
      );
      await t.tap(find.text('open'));
      await t.pumpAndSettle();
      expect(find.byType(BottomSheet), findsOneWidget);
      expect(find.text('Add a detail'), findsOneWidget);
      final name = t.widget<TextField>(find.byType(TextField).first);
      expect(name.focusNode?.hasFocus ?? name.autofocus, isTrue);
      await t.tap(find.widgetWithText(Button, 'Add'));
      await t.pump();
      expect(find.text('Give the detail a name.'), findsOneWidget);
      expect(t.takeException(), isNull);
    },
  );

  testWidgets('an activity entry opens in place to show what was recorded', (
    t,
  ) async {
    Nav.reset();
    Nav.activityTab.value = 1;
    Store.instance.logs = [
      AuditLog(
        id: 'l1',
        action: 'profile_access',
        result: 'allowed',
        reason: 'ok',
        createdAt: DateTime(2026, 12, 22, 12, 40),
        partnerName: 'Demo Shop',
        partnerDomain: 'demo-shop.localhost',
        agentName: 'Claude',
        metadata: const {
          'requestedFields': ['name', 'phone_number'],
          'disclosedFields': ['name'],
          'missing': ['phone_number'],
        },
      ),
    ];
    await t.pumpWidget(app(const ActivityScreen()));
    await t.pump(const Duration(milliseconds: 300));
    expect(find.text('Asked for'), findsNothing);
    await t.tap(find.text('Claude · Demo Shop'));
    await t.pumpAndSettle();
    expect(find.text('Demo Shop · demo-shop.localhost'), findsOneWidget);
    expect(find.text('Asked for'), findsOneWidget);
    expect(find.text('Missing'), findsOneWidget);
    await t.tap(find.text('Claude · Demo Shop'));
    await t.pumpAndSettle();
    expect(find.text('Asked for'), findsNothing);
    expect(t.takeException(), isNull);
  });

  testWidgets(
    'Recent activity on Overview shows the latest six, each with its label, and opens in place',
    (t) async {
      Nav.reset();
      // Nothing active, so Recent activity is the panel that leads.
      Store.instance.signIns = const [];
      Store.instance.logs = [
        for (var i = 0; i < 10; i++)
          AuditLog(
            id: 'r$i',
            action: i.isEven ? 'site_allowed' : 'site_declined',
            result: i.isEven ? 'allowed' : 'denied',
            reason: 'user_requested',
            createdAt: DateTime(2026, 12, 22, 12, 59 - i),
            partnerName: 'Demo Shop',
            partnerDomain: 'demo-shop.localhost',
          ),
      ];
      t.view.physicalSize = const Size(430 * 3, 2000 * 3);
      t.view.devicePixelRatio = 3;
      addTearDown(t.view.reset);
      await t.pumpWidget(
        app(
          const AppShell(
            tabs: [
              OverviewScreen(),
              ProfileScreen(),
              AgentsScreen(),
              ActivityScreen(),
            ],
          ),
        ),
      );
      await t.pump(const Duration(milliseconds: 300));
      expect(find.byType(LogRow), findsNWidgets(6));
      expect(find.text('allowed'), findsNWidgets(3));
      expect(find.text('denied'), findsNWidgets(3));

      await t.tap(find.text('Site allowed').first);
      await t.pumpAndSettle();
      expect(find.text('By'), findsOneWidget);
      expect(find.text('Demo Shop · demo-shop.localhost'), findsOneWidget);
      expect(t.takeException(), isNull);
    },
  );

  testWidgets(
    'An ended sign-in reads "ended" in red with the power icon, not "allowed"',
    (t) async {
      Nav.reset();
      Store.instance.signIns = const [];
      Store.instance.logs = [
        AuditLog(
          id: 'e1',
          action: 'sign_in_ended',
          result: 'allowed',
          reason: 'user_requested',
          createdAt: DateTime(2026, 12, 22, 17, 20),
          partnerName: 'Demo Shop',
        ),
      ];
      t.view.physicalSize = const Size(430 * 3, 2000 * 3);
      t.view.devicePixelRatio = 3;
      addTearDown(t.view.reset);
      await t.pumpWidget(
        app(
          const AppShell(
            tabs: [
              OverviewScreen(),
              ProfileScreen(),
              AgentsScreen(),
              ActivityScreen(),
            ],
          ),
        ),
      );
      await t.pump(const Duration(milliseconds: 300));
      expect(find.text('Sign-in ended'), findsOneWidget);
      expect(find.text('ended'), findsOneWidget);
      expect(find.text('allowed'), findsNothing);
      final icon = t.widget<Icon>(
        find.byIcon(Icons.power_settings_new_rounded).first,
      );
      expect(icon.color, GT.danger);
      await t.tap(find.text('Sign-in ended'));
      await t.pumpAndSettle();
      expect(find.text('Ended'), findsOneWidget);
      expect(t.takeException(), isNull);
    },
  );

  testWidgets(
    'Overview: what needs you stacks like an iPhone; tapping the top opens them all; a permission drops open with its details and buttons, never the call screen',
    (t) async {
      Nav.reset();
      Store.instance.logs = const [];
      Store.instance.signIns = const [];
      PermissionAsk ask(String id, String agentId, String label) =>
          PermissionAsk.fromJson({
            'id': id,
            'agent': {'id': agentId, 'platform': 'claude', 'label': label},
            'site': {'name': 'oppX', 'domain': 'oppx.app'},
            'requestedAt': DateTime.now().toUtc().toIso8601String(),
            'grant': {
              'id': 'g-$agentId',
              'agentId': agentId,
              'consentedFields': ['name'],
              'expiresAt': DateTime(2026, 12, 1).toIso8601String(),
              'createdAt': DateTime(2026, 11, 1).toIso8601String(),
            },
          });
      Store.instance.notices = Notices(
        sites: 1,
        permissions: [
          ask('p1', 'a1', 'Work Claude'),
          ask('p2', 'a2', 'Home Claude'),
        ],
      );
      addTearDown(() => Store.instance.notices = const Notices());
      t.view.physicalSize = const Size(430 * 3, 2000 * 3);
      t.view.devicePixelRatio = 3;
      addTearDown(t.view.reset);
      await t.pumpWidget(
        app(
          const AppShell(
            tabs: [
              OverviewScreen(),
              ProfileScreen(),
              AgentsScreen(),
              ActivityScreen(),
            ],
          ),
        ),
      );
      await t.pump(const Duration(milliseconds: 300));
      // Stacked: the newest shows, with how many more; recent activity keeps its place.
      expect(
        find.text('Work Claude needs its permission renewed'),
        findsOneWidget,
      );
      expect(
        find.text('Home Claude needs its permission renewed'),
        findsNothing,
      );
      expect(find.text('2 more'), findsOneWidget);
      expect(find.text('Recent activity'), findsOneWidget);

      // Tapping the top opens them all.
      // Dragging it down opens it out, the same as tapping it.
      final folded = t.widgetList(find.byType(CardBox)).length;
      final blurs = t.widgetList(find.byType(BackdropFilter)).length;
      await t.fling(find.text('2 more'), const Offset(0, 200), 1000);
      await t.pumpAndSettle();
      expect(find.text('2 more'), findsNothing);
      // The page behind blurs back while they are open: one more filter than
      // the page carries of its own.
      expect(t.widgetList(find.byType(BackdropFilter)).length, blurs + 1);
      // Opened, each ask stands alone in its own card: the one stacked card
      // becomes one per ask.
      expect(
        t.widgetList(find.byType(CardBox)).length,
        greaterThan(folded + 1),
      );
      // Fold it back and open it by tapping instead: both ways work.
      await t.fling(
        find.text('Home Claude needs its permission renewed'),
        const Offset(0, -200),
        1000,
      );
      await t.pumpAndSettle();
      expect(find.text('2 more'), findsOneWidget);
      await t.tap(find.text('2 more'));
      await t.pumpAndSettle();
      // No button to fold it back: the swipe is the way.
      expect(find.text('Show less'), findsNothing);
      expect(
        find.text('Home Claude needs its permission renewed'),
        findsOneWidget,
      );

      // A permission drops open in place: details and buttons, no call screen.
      await t.tap(find.text('Home Claude needs its permission renewed'));
      await t.pumpAndSettle();
      expect(find.byType(RequestScreen), findsNothing);
      expect(find.text('oppX · oppx.app'), findsOneWidget);
      expect(find.text('Not now'), findsOneWidget);
      expect(find.text('Renew'), findsOneWidget);

      // Each opened card swipes away on its own, either way. Clearing does not
      // answer it: the ask is still there, only the card is gone.
      final showing = t.widgetList(find.byType(Dismissible)).length;
      expect(showing, greaterThan(1));
      await t.drag(find.byType(Dismissible).last, const Offset(500, 0));
      await t.pumpAndSettle();
      expect(t.widgetList(find.byType(Dismissible)).length, showing - 1);

      // Swiping the open stack up folds it back, one card the fewer.
      await t.fling(
        find.text('Home Claude needs its permission renewed'),
        const Offset(0, -200),
        1000,
      );
      await t.pumpAndSettle();
      expect(find.text('1 more'), findsOneWidget);

      // Shut, one swipe clears the whole stack.
      await t.drag(find.byType(Dismissible).first, const Offset(-500, 0));
      await t.pumpAndSettle();
      expect(find.textContaining('All set'), findsOneWidget);
    },
  );

  testWidgets(
    'Overview: Recent activity first, Active activities one swipe away, listing active sign-ins and permissions',
    (t) async {
      Nav.reset();
      Store.instance.logs = const [];
      SignIn si(String id, String site, int minute, {bool active = true}) =>
          SignIn(
            id: id,
            site: SiteRef(name: site, domain: '${site.toLowerCase()}.test'),
            agent: const AgentRef(
              id: 'a1',
              label: 'Claude',
              platform: 'claude',
            ),
            signedInAt: DateTime(2026, 12, 22, 12, minute),
            active: active,
          );
      Store.instance.signIns = [
        si('s1', 'Alpha', 1),
        si('s2', 'Bravo', 2),
        si('s3', 'Charlie', 3),
        si('s4', 'Delta', 4),
        si('s5', 'Ended', 5, active: false),
      ];
      t.view.physicalSize = const Size(430 * 3, 2000 * 3);
      t.view.devicePixelRatio = 3;
      addTearDown(t.view.reset);
      Widget shell() => app(
        const AppShell(
          tabs: [
            OverviewScreen(),
            ProfileScreen(),
            AgentsScreen(),
            ActivityScreen(),
          ],
        ),
      );
      await t.pumpWidget(shell());
      await t.pump(const Duration(milliseconds: 300));
      // Recent activity is always first, even with sign-ins active; swipe left for Active.
      // Both names show from the start, like History and Granted permission on
      // a permission: the panel you are not on is never hidden. Only which one
      // is open changes.
      expect(find.text('Recent activity'), findsOneWidget);
      expect(find.text('Active activities'), findsOneWidget);
      expect(find.textContaining("Nothing's happened yet"), findsOneWidget);
      expect(find.byType(ActiveSignInRow), findsNothing);
      await t.fling(
        find.textContaining("Nothing's happened yet"),
        const Offset(-300, 0),
        1000,
      );
      await t.pumpAndSettle();
      expect(find.textContaining("Nothing's happened yet"), findsNothing);
      expect(find.text('Recent activity'), findsOneWidget);
      expect(find.text('Active activities'), findsOneWidget);
      expect(find.byType(ActiveSignInRow), findsNWidgets(3));
      // Newest first; the oldest active one and the ended one are left out.
      expect(find.text('Delta'), findsOneWidget);
      expect(find.text('Alpha'), findsNothing);
      expect(find.text('Ended'), findsNothing);
      expect(find.text('See all 4 sign-ins'), findsOneWidget);

      await t.tap(find.text('Delta'));
      await t.pumpAndSettle();
      expect(find.text('End sign-in'), findsOneWidget);
      expect(find.textContaining('delta.test'), findsOneWidget);

      // Ending asks first; Cancel leaves it signed in.
      await t.tap(find.text('End sign-in'));
      await t.pumpAndSettle();
      expect(find.text('End sign-in?'), findsOneWidget);
      expect(
        find.text('Claude is signed out of Delta straight away.'),
        findsOneWidget,
      );
      await t.tap(find.text('Cancel'));
      await t.pumpAndSettle();
      expect(find.text('End sign-in?'), findsNothing);
      expect(find.byType(ActiveSignInRow), findsNWidgets(3));

      // Once a sign-in has ended, the panel updates straight away.
      Store.instance.signIns = [
        si('s1', 'Alpha', 1),
        si('s2', 'Bravo', 2),
        si('s3', 'Charlie', 3),
        si('s4', 'Delta', 4, active: false),
      ];
      Store.instance.notifyListeners();
      await t.pumpAndSettle();
      expect(find.text('Delta'), findsNothing);
      expect(find.text('Alpha'), findsOneWidget);
      expect(find.text('See all 3 sign-ins'), findsNothing);

      // Swipe right goes back to Recent activity.
      await t.fling(find.text('Alpha'), const Offset(300, 0), 1000);
      await t.pumpAndSettle();
      expect(find.textContaining("Nothing's happened yet"), findsOneWidget);

      // Tapping a name opens its panel too, without a swipe.
      await t.tap(find.text('Active activities'));
      await t.pumpAndSettle();
      expect(find.textContaining("Nothing's happened yet"), findsNothing);
      await t.tap(find.text('Recent activity'));
      await t.pumpAndSettle();
      expect(find.textContaining("Nothing's happened yet"), findsOneWidget);

      // With no sign-ins active, the active permission still shows: not "nothing active".
      Store.instance.signIns = [si('s5', 'Ended', 5, active: false)];
      Store.instance.notifyListeners();
      await t.pumpAndSettle();
      await t.fling(
        find.textContaining("Nothing's happened yet"),
        const Offset(-300, 0),
        1000,
      );
      await t.pumpAndSettle();
      expect(find.byType(ActiveSignInRow), findsNothing);
      expect(find.byType(ActivePermissionRow), findsOneWidget);
      expect(find.textContaining('Nothing active right now'), findsNothing);
      expect(find.textContaining(' · until '), findsOneWidget);
      // Only the active permission: the expired one is left out.
      expect(find.text('permitted'), findsOneWidget);

      // With nothing active at all, the panel says so.
      final grants = Store.instance.grants;
      Store.instance.grants = const [];
      Store.instance.notifyListeners();
      await t.pumpAndSettle();
      expect(find.textContaining('Nothing active right now'), findsOneWidget);
      expect(find.byType(ActivePermissionRow), findsNothing);
      Store.instance.grants = grants;

      // Tapping a permission drops it open in place, like a sign-in beside it.
      Store.instance.notifyListeners();
      await t.pumpAndSettle();
      await t.tap(find.byType(ActivePermissionRow));
      await t.pumpAndSettle();
      // Everything the permission has is in the drop-down: its own row, with
      // the menu and, a tap further, its history. No page opens.
      expect(find.byType(PermissionRow), findsOneWidget);
      expect(find.textContaining('Total permissions:'), findsOneWidget);
      expect(t.takeException(), isNull);
    },
  );
}
