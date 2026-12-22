import 'package:flutter/widgets.dart';

import '../data/settings.dart';
import 'nav.dart';

/// For a tab's first page: tapping its tab again scrolls back to the top.
mixin ScrollToTop<W extends StatefulWidget> on State<W> {
  final scroll = ScrollController();
  int get tabIndex;

  void _onReselect() {
    if (Nav.reselected.value.$1 != tabIndex || !scroll.hasClients) return;
    if (Settings.instance.reduceMotion) {
      scroll.jumpTo(0);
    } else {
      scroll.animateTo(
        0,
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeOutCubic,
      );
    }
  }

  @override
  void initState() {
    super.initState();
    Nav.reselected.addListener(_onReselect);
  }

  @override
  void dispose() {
    Nav.reselected.removeListener(_onReselect);
    scroll.dispose();
    super.dispose();
  }
}
