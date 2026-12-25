import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// House rules that hold across the whole app, checked on every test run.
void main() {
  Iterable<File> sources() => [
    ...Directory('lib')
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart')),
    ...Directory('docs')
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.md')),
    File('README.md'),
  ];

  test('no em or en dashes anywhere in the app or its docs', () {
    final offenders = <String>[];
    for (final f in sources()) {
      final lines = f.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        if (lines[i].contains('\u2014') || lines[i].contains('\u2013')) {
          offenders.add('${f.path}:${i + 1}');
        }
      }
    }
    expect(
      offenders,
      isEmpty,
      reason: 'Use a comma, colon, full stop or brackets instead.',
    );
  });

  test(
    'nothing in the app can start a ring: only the Assentry service rings',
    () {
      final offenders = <String>[];
      final ringCall = RegExp(r"""['"]/me/rings[^'"]*['"]""");
      for (final f in sources().where((f) => f.path.endsWith('.dart'))) {
        for (final m in ringCall.allMatches(f.readAsStringSync())) {
          final path = m.group(0)!;
          // Reading rings, and saying one was answered, are the only calls allowed.
          final allowed = path == "'/me/rings'" || path.endsWith("/answered'");
          if (!allowed) offenders.add('${f.path}: $path');
        }
      }
      expect(offenders, isEmpty);
    },
  );

  test('every page uses the page template with a title and subtitle', () {
    final screens = Directory('lib/screens')
        .listSync(recursive: true)
        .whereType<File>()
        .where(
          (f) =>
              f.path.endsWith('_screen.dart') &&
              !f.path.contains('/call/') &&
              !f.path.contains('/auth/'),
        );
    for (final f in screens) {
      final s = f.readAsStringSync();
      expect(
        s.contains('AppPage('),
        isTrue,
        reason: '${f.path} must use AppPage',
      );
      expect(
        s.contains('subtitle:'),
        isTrue,
        reason: '${f.path} needs a subtitle',
      );
    }
  });

  test('only the page template draws the menu button', () {
    for (final f in Directory(
      'lib',
    ).listSync(recursive: true).whereType<File>()) {
      if (!f.path.endsWith('.dart') || f.path.endsWith('app_page.dart')) {
        continue;
      }
      final text = f.readAsStringSync();
      expect(
        text.contains('Icons.menu_rounded'),
        isFalse,
        reason: '${f.path} draws its own menu button',
      );
      expect(
        text.contains('showMenu'),
        isFalse,
        reason: '${f.path} turns the menu button off',
      );
    }
  });

  test('a ring as a call is iPhone only, and never fakes a phone call', () {
    // This rule used to forbid CallKit, PushKit and VoIP outright: a ring was
    // always a notification. A notification cannot take over a locked phone,
    // which is the whole point of a ring, so that was reversed deliberately and
    // the ring now arrives as a call on iPhone.
    //
    // What stays forbidden is the part that was right: a ring is still not a
    // phone call. It never goes in the Phone app's recents, and nothing offers
    // to call anyone back. Android keeps its own full-screen ring and has no
    // business with any of this.
    final callWords = ['callkit', 'pushkit', 'voip', 'pkpushregistry'];
    for (final f in Directory(
      'android/app/src/main',
    ).listSync(recursive: true).whereType<File>()) {
      if (!RegExp(r'\.(kt|xml)$').hasMatch(f.path)) continue;
      final text = f.readAsStringSync().toLowerCase();
      for (final word in callWords) {
        expect(
          text.contains(word),
          isFalse,
          reason: '${f.path} mentions $word',
        );
      }
    }
    final swift = File('ios/Runner/CallRing.swift').readAsStringSync();
    expect(
      swift.contains('includesCallsInRecents = false'),
      isTrue,
      reason: 'a ring must stay out of the Phone app\'s recents',
    );
  });

  test(
    'dates are picked from a bottom sheet, never the centre-screen calendar',
    () {
      for (final f in Directory(
        'lib',
      ).listSync(recursive: true).whereType<File>()) {
        if (!f.path.endsWith('.dart')) continue;
        expect(
          f.readAsStringSync().contains('showDatePicker('),
          isFalse,
          reason: f.path,
        );
      }
    },
  );
}
