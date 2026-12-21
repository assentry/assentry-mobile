import 'package:flutter/material.dart';

import '../core/haptics.dart';
import '../core/theme.dart';
import '../data/settings.dart';
import 'widgets.dart';

/// One tile per theme: a mini preview in that theme's own colours (band, page, card,
/// highlight), its name under it, and a tick on the chosen one. Used in the menu and Settings.
class ThemeTiles extends StatelessWidget {
  const ThemeTiles({super.key, this.onPicked});
  final VoidCallback? onPicked;

  @override
  Widget build(BuildContext context) {
    final phone = MediaQuery.platformBrightnessOf(context);
    final options = [
      (Palette.autoId, 'Match phone', Palette.resolve(Palette.autoId, phone)),
      for (final p in Palette.all) (p.id, p.name, p),
    ];
    return ListenableBuilder(
      listenable: Settings.instance,
      builder: (context, _) => SizedBox(
        height: 104,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: GT.margin),
          itemCount: options.length,
          separatorBuilder: (_, _) => const SizedBox(width: 10),
          itemBuilder: (_, i) {
            final (id, name, p) = options[i];
            final on = Settings.instance.theme == id;
            return Pressable(
              semantics: on ? '$name theme, chosen' : '$name theme',
              onTap: () {
                Haptics.select();
                Settings.instance.setTheme(id);
                onPicked?.call();
              },
              child: Column(
                children: [
                  Container(
                    width: 64,
                    height: 72,
                    clipBehavior: Clip.antiAlias,
                    decoration: BoxDecoration(
                      color: p.page,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: on ? GT.brand : GT.cardBorder, width: on ? 2.5 : 1),
                    ),
                    child: Stack(
                      children: [
                        Column(children: [
                          Container(height: 24, color: p.band),
                          const SizedBox(height: 8),
                          Container(
                            margin: const EdgeInsets.symmetric(horizontal: 8),
                            height: 26,
                            decoration: BoxDecoration(
                              color: p.dark ? const Color(0x22FFFFFF) : p.card,
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(color: p.cardBorder),
                            ),
                            child: Align(
                              alignment: Alignment.centerLeft,
                              child: Container(
                                margin: const EdgeInsets.only(left: 6),
                                width: 18,
                                height: 6,
                                decoration: BoxDecoration(color: p.brand, borderRadius: BorderRadius.circular(3)),
                              ),
                            ),
                          ),
                        ]),
                        if (id == Palette.autoId)
                          Positioned(
                            right: 0,
                            top: 0,
                            bottom: 0,
                            width: 32,
                            child: Container(color: Palette.midnight.page.withValues(alpha: 0.85)),
                          ),
                        if (on)
                          Positioned(
                            right: 4,
                            bottom: 4,
                            child: Container(
                              decoration: BoxDecoration(color: GT.brand, shape: BoxShape.circle),
                              padding: const EdgeInsets.all(2),
                              child: Icon(Icons.check_rounded, size: 14, color: GT.onBrand),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(name, style: T.secondary(weight: on ? FontWeight.w600 : FontWeight.w400).copyWith(fontSize: 12)),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}
