import 'package:flutter/material.dart';

import '../core/config.dart';
import '../core/theme.dart';
import '../data/settings.dart';

/// Assentry's mark (the double A), from the brand files, in any colour.
class BrandMark extends StatelessWidget {
  const BrandMark({super.key, this.size = 32, this.color});

  /// The mark's height.
  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) => Image.asset(
    'assets/brand/mark.png',
    height: size,
    color: color ?? GT.bandInk,
    colorBlendMode: BlendMode.srcIn,
    filterQuality: FilterQuality.high,
    semanticLabel: Config.appName,
  );
}

/// Assentry's logo (the mark with "ssentry"), from the brand files, with the tagline if asked.
class Wordmark extends StatelessWidget {
  const Wordmark({super.key, this.size = 34, this.color, this.tagline = false});

  /// About the size of the letters; the logo is drawn a little taller to fit the mark.
  final double size;
  final Color? color;
  final bool tagline;

  @override
  Widget build(BuildContext context) {
    final c = color ?? GT.bandInk;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Image.asset(
          'assets/brand/wordmark.png',
          height: size * 1.3,
          color: c,
          colorBlendMode: BlendMode.srcIn,
          filterQuality: FilterQuality.high,
          semanticLabel: Config.appName,
        ),
        if (tagline) ...[
          const SizedBox(height: 12),
          Text(
            Config.tagline,
            textAlign: TextAlign.center,
            style: T.secondary(color: c.withValues(alpha: 0.72)),
          ),
        ],
      ],
    );
  }
}

/// What shows while something takes time to appear: the A mark, gently pulsing in
/// size and brightness. With reduced motion it holds still, a little faded.
class ALoader extends StatefulWidget {
  const ALoader({super.key, this.size = 32, this.color});
  final double size;

  /// Brand colour unless given (white on the ring screen, the button's own colour).
  final Color? color;

  @override
  State<ALoader> createState() => _ALoaderState();
}

class _ALoaderState extends State<ALoader> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );

  @override
  void initState() {
    super.initState();
    if (!Settings.instance.reduceMotion) {
      _c.repeat(reverse: true);
    } else {
      _c.value = 0.5;
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final curve = CurvedAnimation(parent: _c, curve: Curves.easeInOut);
    return Semantics(
      label: 'Loading',
      child: ExcludeSemantics(
        child: FadeTransition(
          opacity: Tween(begin: 0.4, end: 1.0).animate(curve),
          child: ScaleTransition(
            scale: Tween(begin: 0.88, end: 1.06).animate(curve),
            child: BrandMark(
              size: widget.size,
              color: widget.color ?? GT.brand,
            ),
          ),
        ),
      ),
    );
  }
}
