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
