import 'package:flutter/material.dart';

import '../core/config.dart';
import '../core/theme.dart';

/// The Assentry mark: a white "A" on the brand tile, as on the website's icon.
class BrandMark extends StatelessWidget {
  const BrandMark({super.key, this.size = 32});
  final double size;

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(size * 0.28),
        ),
        child: Text(
          'A',
          style: TextStyle(
            fontFamily: 'Helvetica',
            fontFamilyFallback: const ['Arial'],
            fontWeight: FontWeight.w700,
            fontSize: size * 0.62,
            height: 1,
            color: const Color(0xFF15293D),
          ),
        ),
      );
}

/// The wordmark, drawn as text like the website's logo so it stays sharp at any size.
class Wordmark extends StatelessWidget {
  const Wordmark({super.key, this.size = 34, this.color, this.tagline = false});
  final double size;
  final Color? color;
  final bool tagline;

  @override
  Widget build(BuildContext context) {
    final c = color ?? GT.bandInk;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          Config.appName,
          style: TextStyle(
            fontFamily: 'Helvetica',
            fontFamilyFallback: const ['Arial'],
            fontWeight: FontWeight.w700,
            fontSize: size,
            letterSpacing: -size * 0.02,
            height: 1.05,
            color: c,
          ),
        ),
        if (tagline) ...[
          const SizedBox(height: 6),
          Text(
            Config.tagline,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'Helvetica',
              fontFamilyFallback: const ['Arial'],
              fontSize: size * 0.36,
              height: 1.2,
              color: c.withValues(alpha: 0.72),
            ),
          ),
        ],
      ],
    );
  }
}
