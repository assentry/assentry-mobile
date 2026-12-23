import 'package:flutter/material.dart';

import 'toast.dart';

import '../core/haptics.dart';
import '../core/theme.dart';
import '../data/settings.dart';
import 'widgets.dart';

/// One small round swatch per theme (its header colour and its accent), its name under it,
/// and a ring around the chosen one. Picking one changes the theme at once; nothing closes.
class ThemeTiles extends StatelessWidget {
  const ThemeTiles({super.key});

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
        height: 70,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          physics: const ClampingScrollPhysics(),
          padding: const EdgeInsets.symmetric(horizontal: GT.margin),
          itemCount: options.length,
          separatorBuilder: (_, _) => const SizedBox(width: 4),
          itemBuilder: (_, i) {
            final (id, name, p) = options[i];
            final on = Settings.instance.theme == id;
            // Match phone is the day and night symbol (light page, black page, the auto
            // icon on top), so it never looks like Navy; the others show their header and accent.
            final auto = id == Palette.autoId;
            final (left, right) = auto
                ? (Palette.navy.page, Palette.midnight.page)
                : (p.band, p.accent);
            return Pressable(
              semantics: on ? '$name theme, chosen' : '$name theme',
              onTap: () {
                Haptics.select();
                Settings.instance.setTheme(id);
                Toast.show('$name theme', log: false);
              },
              child: SizedBox(
                width: 64,
                child: Column(
                  children: [
                    Container(
                      width: 42,
                      height: 42,
                      padding: const EdgeInsets.all(3),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: on ? GT.brand : Colors.transparent,
                          width: 2,
                        ),
                      ),
                      child: Container(
                        clipBehavior: Clip.antiAlias,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(color: GT.cardBorder),
                        ),
                        // Stretch, or the halves have no height and the swatch looks empty.
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Expanded(child: ColoredBox(color: left)),
                                Expanded(child: ColoredBox(color: right)),
                              ],
                            ),
                            if (auto)
                              const Center(
                                child: Icon(
                                  Icons.brightness_auto_rounded,
                                  size: 18,
                                  color: Color(0xFF8A8F98),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      name,
                      maxLines: 1,
                      // Tiny labels under fixed swatches: grow a little with large text, not more.
                      textScaler: MediaQuery.textScalerOf(context)
                          .clamp(maxScaleFactor: 1.1),
                      overflow: TextOverflow.ellipsis,
                      style: T
                          .secondary(
                            weight: on ? FontWeight.w600 : FontWeight.w400,
                            color: on ? GT.ink : GT.ink2,
                          )
                          .copyWith(fontSize: 11.5),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
