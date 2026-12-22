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

  test('a ring is never a real call: no CallKit, PushKit or VoIP anywhere', () {
    final roots = ['lib', 'ios/Runner', 'android/app/src/main'];
    for (final root in roots) {
      for (final f in Directory(
        root,
      ).listSync(recursive: true).whereType<File>()) {
        if (!RegExp(r'\.(dart|swift|kt|plist|xml|entitlements)$')
            .hasMatch(f.path)) {
          continue;
        }
        final text = f.readAsStringSync().toLowerCase();
        for (final word in ['callkit', 'pushkit', 'voip', 'pkpushregistry']) {
          expect(
            text.contains(word),
            isFalse,
            reason: '${f.path} mentions $word',
          );
        }
      }
    }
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
