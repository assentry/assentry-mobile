import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/haptics.dart';
import '../../core/theme.dart';
import '../../data/store.dart';
import '../nav.dart';
import '../widgets.dart';

/// Hosts every page: the bottom navigation and one navigator per tab, so a page
/// opened with AppPage.open keeps the bottom navigation and its tab's history.
class AppShell extends StatelessWidget {
  const AppShell({super.key, required this.tabs});
  final List<Widget> tabs;

  static const items = [
    (Icons.space_dashboard_outlined, Icons.space_dashboard_rounded, 'Overview'),
    (Icons.person_outline_rounded, Icons.person_rounded, 'Profile'),
    (Icons.smart_toy_outlined, Icons.smart_toy_rounded, 'Agents'),
    (Icons.timeline_outlined, Icons.timeline_rounded, 'Activity'),
  ];

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<int>(
      valueListenable: Nav.tab,
      builder: (context, index, _) => PopScope(
        canPop: false,
        // Android back: the page on top, then Overview, then out of the app.
        onPopInvokedWithResult: (didPop, _) {
          if (didPop) return;
          final nav = Nav.current;
          if (nav != null && nav.canPop()) {
            nav.pop();
          } else if (index != Nav.overview) {
            Nav.goTab(Nav.overview);
          } else {
            SystemNavigator.pop();
          }
        },
        child: Scaffold(
          backgroundColor: GT.page,
          body: IndexedStack(
            index: index,
            children: [
              for (var i = 0; i < tabs.length; i++)
                HeroControllerScope.none(
                  child: Navigator(
                    key: Nav.tabNavigators[i],
                    observers: [Nav.stacks[i]],
                    onGenerateRoute: (_) =>
                        MaterialPageRoute(builder: (_) => tabs[i]),
                  ),
                ),
            ],
          ),
          bottomNavigationBar: _BottomNav(index: index),
        ),
      ),
    );
  }
}

class _BottomNav extends StatelessWidget {
  const _BottomNav({required this.index});
  final int index;

  @override
  Widget build(BuildContext context) {
    return ClipRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
        child: Container(
          decoration: BoxDecoration(
            color: GT.dark
                ? const Color(0xCC000000)
                : GT.card.withValues(alpha: 0.92),
            border: Border(top: BorderSide(color: GT.rule)),
          ),
          child: SafeArea(
            top: false,
            child: SizedBox(
              height: 64,
              child: ListenableBuilder(
                listenable: Store.instance,
                builder: (context, _) {
                  final n = Store.instance.notices;
                  return Row(
                    children: List.generate(AppShell.items.length, (i) {
                      final (icon, active, label) = AppShell.items[i];
                      final on = i == index;
                      final count = i == Nav.activity ? n.sites : 0;
                      final dot = i == Nav.profile && n.count > 0;
                      return Expanded(
                        child: Semantics(
                          button: true,
                          selected: on,
                          label: count > 0
                              ? '$label, $count waiting'
                              : (dot ? '$label, needs attention' : label),
                          excludeSemantics: true,
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: () {
                              if (on) {
                                Nav.reselect(i);
                              } else {
                                Haptics.select();
                                Nav.goTab(i);
                              }
                            },
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Stack(
                                  clipBehavior: Clip.none,
                                  children: [
                                    // The chosen tab shows by colour alone, with no background.
                                    SizedBox(
                                      width: 56,
                                      height: 30,
                                      child: Icon(
                                        on ? active : icon,
                                        size: 24,
                                        color: on ? GT.brand : GT.ink2,
                                      ),
                                    ),
                                    if (count > 0)
                                      Positioned(
                                        right: 4,
                                        top: -4,
                                        child: CountBadge(count),
                                      ),
                                    if (dot)
                                      Positioned(
                                        right: 12,
                                        top: 0,
                                        child: Container(
                                          width: 8,
                                          height: 8,
                                          decoration: const BoxDecoration(
                                            color: Color(0xFFDC2626),
                                            shape: BoxShape.circle,
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                // Tab labels grow with the text size only a little, as on iOS, so the bar keeps its height.
                                MediaQuery.withClampedTextScaling(
                                  maxScaleFactor: 1.1,
                                  child: Text(
                                    label,
                                    maxLines: 1,
                                    style: T.tab(
                                      on: on,
                                      color: on ? GT.ink : GT.ink2,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    }),
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}
