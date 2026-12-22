import 'package:flutter/material.dart';

import '../core/config.dart';
import '../core/theme.dart';
import 'template/menu_sheet.dart' show openWeb;

/// Privacy and Terms, small, under the sign in forms.
class LegalLinks extends StatelessWidget {
  const LegalLinks({super.key, this.onBand = false});
  final bool onBand;
  @override
  Widget build(BuildContext context) {
    final c = onBand ? GT.bandInk.withValues(alpha: 0.7) : GT.ink2;
    Widget link(String label, String path) => TextButton(
      onPressed: () => openWeb(Config.web(path)),
      child: Text(
        label,
        style: T
            .secondary(color: c)
            .copyWith(decoration: TextDecoration.underline, decorationColor: c),
      ),
    );
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        link('Privacy', '/privacy'),
        Text('·', style: T.secondary(color: c)),
        link('Terms', '/terms'),
      ],
    );
  }
}
