import 'package:flutter/material.dart';

/// Remembers which pages are open in one navigator, so the same page is never stacked twice.
class PageStack extends NavigatorObserver {
  final List<String?> names = [];
  @override
  void didPush(Route route, Route? previousRoute) =>
      names.add(route.settings.name);
  @override
  void didPop(Route route, Route? previousRoute) =>
      names.isNotEmpty ? names.removeLast() : null;
  @override
  void didRemove(Route route, Route? previousRoute) =>
      names.remove(route.settings.name);
  @override
  void didReplace({Route? newRoute, Route? oldRoute}) {
    final i = names.indexOf(oldRoute?.settings.name);
    if (i >= 0) names[i] = newRoute?.settings.name;
  }
}

/// The four tabs and the pages open in each.
abstract final class Nav {
  static const overview = 0, profile = 1, agents = 2, activity = 3;

  static final tab = ValueNotifier<int>(0);
  static List<GlobalKey<NavigatorState>> tabNavigators = List.generate(
    4,
    (_) => GlobalKey<NavigatorState>(),
  );
  static List<PageStack> stacks = List.generate(4, (_) => PageStack());

  /// The navigator above everything (sign in, the call screen).
  static final root = GlobalKey<NavigatorState>();

  /// Fresh navigators, so every page starts again (on sign in and sign out).
  static void reset() {
    tabNavigators = List.generate(4, (_) => GlobalKey<NavigatorState>());
    stacks = List.generate(4, (_) => PageStack());
    tab.value = 0;
  }

  static NavigatorState? get current => tabNavigators[tab.value].currentState;

  /// Opens a page in the current tab, never twice: if it's showing, nothing happens;
  /// if it's further back, the app goes back to it.
  static Future<T?> open<T>(BuildContext context, Widget page, {String? id}) {
    final nav = Navigator.of(context);
    final name = id ?? page.runtimeType.toString();
    final stack = stacks.firstWhere(
      (s) => s.navigator == nav,
      orElse: () => PageStack(),
    );
    if (stack.names.isNotEmpty && stack.names.last == name) {
      return Future.value(null);
    }
    if (stack.names.contains(name)) {
      nav.popUntil((r) => r.settings.name == name);
      return Future.value(null);
    }
    return nav.push<T>(
      MaterialPageRoute(
        builder: (_) => page,
        settings: RouteSettings(name: name),
      ),
    );
  }

  /// Tapping the current tab again: back to its first page, then to the top.
  static final reselected = ValueNotifier<(int, int)>((0, 0));
  static void reselect(int i) {
    final nav = tabNavigators[i].currentState;
    if (nav != null && nav.canPop()) {
      nav.popUntil((r) => r.isFirst);
    } else {
      reselected.value = (i, reselected.value.$2 + 1);
    }
  }

  static void goTab(int i, {bool toRoot = true}) {
    if (toRoot) tabNavigators[i].currentState?.popUntil((r) => r.isFirst);
    tab.value = i;
  }

  /// Activity has two tabs; other screens can ask for one of them.
  static final activityTab = ValueNotifier<int>(0);

  /// A detail to bring into view on the Profile tab (its key), e.g. after "Fill it in".
  static final profileField = ValueNotifier<String?>(null);
}
