import 'package:flutter/material.dart';

import '../core/haptics.dart';
import '../core/theme.dart';
import '../data/settings.dart';
import 'widgets.dart';

/// Panels you swipe between sideways, one at a time, with dots under them showing which
/// one is open (tapping a dot opens it too). Each panel keeps its own height, so rows in
/// it can still open in place.
class SwipePanels extends StatefulWidget {
  const SwipePanels({
    super.key,
    required this.pages,
    required this.labels,
    this.header,
  }) : assert(pages.length == labels.length);
  final List<Widget> pages;

  /// Each panel's name, for the dots' screen reader labels.
  final List<String> labels;

  /// Instead of the dots: a line above the panels showing which one is open, given
  /// the open panel and a way to open another (tapping a name in it).
  final Widget Function(int index, void Function(int) go)? header;

  @override
  State<SwipePanels> createState() => _SwipePanelsState();
}

class _SwipePanelsState extends State<SwipePanels> {
  int _index = 0;
  bool _forward = true;

  void _go(int i) {
    if (i < 0 || i >= widget.pages.length || i == _index) return;
    Haptics.select();
    setState(() {
      _forward = i > _index;
      _index = i;
    });
  }

  @override
  Widget build(BuildContext context) {
    final n = widget.pages.length;
    final index = _index.clamp(0, n - 1);
    final reduce = Settings.instance.reduceMotion;
    final move = Duration(milliseconds: reduce ? 0 : 240);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ?widget.header?.call(index, _go),
        GestureDetector(
          behavior: HitTestBehavior.translucent,
          onHorizontalDragEnd: (d) {
            final v = d.primaryVelocity ?? 0;
            if (v < -150) _go(index + 1);
            if (v > 150) _go(index - 1);
          },
          child: AnimatedSize(
            duration: move,
            curve: Curves.easeOut,
            alignment: Alignment.topCenter,
            child: AnimatedSwitcher(
              duration: move,
              switchInCurve: Curves.easeOut,
              switchOutCurve: Curves.easeIn,
              layoutBuilder: (current, previous) => Stack(
                alignment: Alignment.topCenter,
                children: [...previous, ?current],
              ),
              transitionBuilder: (child, animation) {
                // The new panel slides in from the side you swiped towards.
                final incoming = child.key == ValueKey(index);
                final from = (_forward == incoming) ? 0.12 : -0.12;
                return FadeTransition(
                  opacity: animation,
                  child: SlideTransition(
                    position: Tween(
                      begin: Offset(from, 0),
                      end: Offset.zero,
                    ).animate(animation),
                    child: child,
                  ),
                );
              },
              child: KeyedSubtree(
                key: ValueKey(index),
                child: widget.pages[index],
              ),
            ),
          ),
        ),
        if (n > 1 && widget.header == null) ...[
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (var i = 0; i < n; i++)
                Pressable(
                  semantics: i == index
                      ? '${widget.labels[i]}, panel ${i + 1} of $n, open'
                      : '${widget.labels[i]}, panel ${i + 1} of $n',
                  onTap: () => _go(i),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 4,
                      vertical: 6,
                    ),
                    child: AnimatedContainer(
                      duration: move,
                      width: i == index ? 20 : 7,
                      height: 7,
                      decoration: BoxDecoration(
                        color: i == index
                            ? GT.brand
                            : GT.ink3.withValues(alpha: 0.45),
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ],
    );
  }
}

/// One panel's name on the line above the panels: darker while its own panel is
/// open, with a rounded brand bar under it that fades in as it opens.
class PanelTab extends StatelessWidget {
  const PanelTab(
    this.text, {
    super.key,
    required this.open,
    required this.onTap,
  });
  final String text;
  final bool open;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final move = Duration(
      milliseconds: Settings.instance.reduceMotion ? 0 : 200,
    );
    return Pressable(
      semantics: open ? '$text, open' : text,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.only(top: 4, bottom: 2),
        // The bar is laid under the name rather than beside it in a column, so
        // the name sizes the tab and the bar simply spans it. (An IntrinsicWidth
        // here asks the name for its width twice and trips the text painter.)
        child: Stack(
          children: [
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                text,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: T.secondary(
                  color: open ? GT.ink : GT.ink3,
                  weight: FontWeight.w600,
                ),
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: AnimatedContainer(
                key: ValueKey('indicator $text'),
                duration: move,
                curve: Curves.easeOut,
                height: 3,
                decoration: BoxDecoration(
                  color: open ? GT.brand : Colors.transparent,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The panels' names on one line above them, every name there from the start so the
/// one you are not on is never hidden: the first on the left edge, the last on the
/// right edge, a pipe exactly midway in each gap. Tapping a name opens its panel.
/// Give [flex] when one name is much longer than another; on a narrow screen a name
/// wraps rather than overflowing. Give [padding] to line the names up with what is
/// under them when the panels sit in the page rather than inside a card.
Widget Function(int index, void Function(int) go) panelTabs(
  List<String> names, {
  List<int>? flex,
  EdgeInsets padding = const EdgeInsets.only(bottom: 6),
}) =>
    (index, go) => Padding(
      padding: padding,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          for (var i = 0; i < names.length; i++) ...[
            if (i > 0)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Text('|', style: T.secondary(color: GT.ink3)),
              ),
            Flexible(
              flex: flex == null ? 1 : flex[i],
              child: PanelTab(names[i], open: index == i, onTap: () => go(i)),
            ),
          ],
        ],
      ),
    );
