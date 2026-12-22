import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/haptics.dart';
import '../core/theme.dart';
import '../data/settings.dart';

/// Press feedback without the grey splash: a quick, slight sink and fade.
class Pressable extends StatefulWidget {
  const Pressable({
    super.key,
    required this.child,
    required this.onTap,
    this.onLongPress,
    this.semantics,
  });
  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final String? semantics;
  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  bool _down = false;
  @override
  Widget build(BuildContext context) {
    final enabled = widget.onTap != null;
    return Semantics(
      button: true,
      enabled: enabled,
      label: widget.semantics,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: enabled ? (_) => setState(() => _down = true) : null,
        onTapCancel: () => setState(() => _down = false),
        onTapUp: (_) => setState(() => _down = false),
        onTap: widget.onTap,
        onLongPress: widget.onLongPress,
        child: AnimatedScale(
          scale: _down && !Settings.instance.reduceMotion ? 0.985 : 1,
          duration: const Duration(milliseconds: 120),
          child: AnimatedOpacity(
            opacity: _down ? 0.75 : 1,
            duration: const Duration(milliseconds: 120),
            child: widget.child,
          ),
        ),
      ),
    );
  }
}

/// onBand: white with band-coloured text, for screens drawn straight on the band (sign in).
enum ButtonKind { primary, secondary, danger, success, ghost, onBand }

class Button extends StatelessWidget {
  const Button(
    this.label, {
    super.key,
    required this.onTap,
    this.kind = ButtonKind.primary,
    this.icon,
    this.expand = false,
    this.busy = false,
    this.small = false,
  });
  final String label;
  final VoidCallback? onTap;
  final ButtonKind kind;
  final IconData? icon;
  final bool expand;
  final bool busy;
  final bool small;

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null && !busy;
    final (bg, fg, border) = switch (kind) {
      ButtonKind.primary => (GT.brand, GT.onBrand, GT.brand),
      ButtonKind.success => (GT.success, Colors.white, GT.success),
      ButtonKind.onBand => (GT.bandInk, GT.band, GT.bandInk),
      ButtonKind.secondary => (Colors.transparent, GT.brand, GT.brand),
      ButtonKind.danger => (Colors.transparent, GT.danger, GT.danger),
      ButtonKind.ghost => (Colors.transparent, GT.ink2, Colors.transparent),
    };
    final height = small ? 40.0 : 52.0;
    return Opacity(
      opacity: enabled || busy ? 1 : 0.45,
      child: Pressable(
        onTap: enabled
            ? () {
                if (kind == ButtonKind.danger || kind == ButtonKind.success) {
                  Haptics.press();
                } else {
                  Haptics.select();
                }
                onTap!();
              }
            : null,
        semantics: label,
        child: Container(
          height: height,
          width: expand ? double.infinity : null,
          padding: EdgeInsets.symmetric(horizontal: small ? 14 : 18),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(GT.control),
            border: Border.all(color: border, width: 1.4),
          ),
          child: Row(
            mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (busy)
                SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2, color: fg),
                )
              else ...[
                if (icon != null) ...[
                  Icon(icon, size: 18, color: fg),
                  const SizedBox(width: 8),
                ],
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      label,
                      maxLines: 1,
                      style: T
                          .button(color: fg)
                          .copyWith(fontSize: small ? 14.5 : 15.5),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

enum Tone { success, warn, danger, brand, neutral }

/// A small status label. Colour is never the only signal: it always has a word.
class StatusChip extends StatelessWidget {
  const StatusChip(this.text, {super.key, this.tone = Tone.neutral});
  final String text;
  final Tone tone;
  @override
  Widget build(BuildContext context) {
    final (fg, bg) = switch (tone) {
      Tone.success => (GT.success, GT.successBg),
      Tone.warn => (GT.warn, GT.warnBg),
      Tone.danger => (GT.danger, GT.dangerBg),
      Tone.brand => (GT.brand, GT.brandTint),
      Tone.neutral => (
        GT.ink2,
        GT.dark ? const Color(0x14FFFFFF) : const Color(0xFFEEF0F3),
      ),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(GT.chip),
      ),
      child: Text(text, style: T.label(color: fg).copyWith(letterSpacing: 0.2)),
    );
  }
}

/// A card on the page: white with a soft shadow, or glass on dark themes.
class CardBox extends StatelessWidget {
  const CardBox({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.border,
  });
  final Widget child;
  final EdgeInsets padding;
  final Color? border;
  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: padding,
    decoration: BoxDecoration(
      color: GT.card,
      borderRadius: BorderRadius.circular(GT.radius),
      border: Border.all(
        color: border ?? GT.cardBorder,
        width: border == null ? 1 : 1.5,
      ),
      boxShadow: GT.cardShadow,
    ),
    child: child,
  );
}

/// A heading, a card of rows with dividers, and a note under it.
class CardGroup extends StatelessWidget {
  const CardGroup({
    super.key,
    this.title,
    this.intro,
    required this.children,
    this.note,
    this.border,
    this.trailing,
  });
  final String? title;
  final String? intro;
  final List<Widget> children;
  final String? note;
  final Color? border;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(GT.margin, GT.gap, GT.margin, 0),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (title != null)
          Padding(
            padding: const EdgeInsets.only(left: 6, bottom: 8, right: 6),
            child: Row(
              children: [
                Expanded(child: Text(title!.toUpperCase(), style: T.label())),
                ?trailing,
              ],
            ),
          ),
        if (intro != null)
          Padding(
            padding: const EdgeInsets.only(left: 6, right: 6, bottom: 10),
            child: Text(intro!, style: T.secondary()),
          ),
        CardBox(
          padding: EdgeInsets.zero,
          border: border,
          child: Column(
            children: [
              for (var i = 0; i < children.length; i++) ...[
                if (i > 0) Divider(indent: 16, height: 1, color: GT.rule),
                children[i],
              ],
            ],
          ),
        ),
        if (note != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(6, 8, 6, 0),
            child: Text(note!, style: T.secondary()),
          ),
      ],
    ),
  );
}

/// One row: optional leading tile, a title, an optional second and third line, and a trailing widget.
class RowTile extends StatelessWidget {
  const RowTile({
    super.key,
    required this.title,
    this.subtitle,
    this.detail,
    this.leading,
    this.trailing,
    this.onTap,
    this.titleColor,
    this.chevron,
  });
  final String title;
  final String? subtitle;
  final String? detail;
  final Widget? leading;
  final Widget? trailing;
  final VoidCallback? onTap;
  final Color? titleColor;
  final bool? chevron;

  @override
  Widget build(BuildContext context) {
    final row = ConstrainedBox(
      constraints: BoxConstraints(minHeight: subtitle == null ? 56 : 68),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          children: [
            if (leading != null) ...[leading!, const SizedBox(width: 12)],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(title, style: T.rowTitle(color: titleColor)),
                  if (subtitle != null) ...[
                    const SizedBox(height: 2),
                    Text(subtitle!, style: T.secondary()),
                  ],
                  if (detail != null) ...[
                    const SizedBox(height: 2),
                    Text(detail!, style: T.secondary(color: GT.ink3)),
                  ],
                ],
              ),
            ),
            if (trailing != null) ...[const SizedBox(width: 10), trailing!],
            if (chevron ?? onTap != null) ...[
              const SizedBox(width: 6),
              Icon(Icons.chevron_right_rounded, size: 22, color: GT.ink3),
            ],
          ],
        ),
      ),
    );
    return onTap == null
        ? row
        : Pressable(onTap: onTap, semantics: title, child: row);
  }
}

class SwitchRow extends StatelessWidget {
  const SwitchRow({
    super.key,
    required this.title,
    this.subtitle,
    required this.value,
    required this.onChanged,
  });
  final String title;
  final String? subtitle;
  final bool value;
  final ValueChanged<bool>? onChanged;
  @override
  Widget build(BuildContext context) => RowTile(
    title: title,
    subtitle: subtitle,
    chevron: false,
    onTap: onChanged == null
        ? null
        : () {
            Haptics.select();
            onChanged!(!value);
          },
    trailing: Switch.adaptive(
      value: value,
      activeTrackColor: GT.success,
      onChanged: onChanged == null
          ? null
          : (v) {
              Haptics.select();
              onChanged!(v);
            },
    ),
  );
}

/// Two or three equal parts across the full width; the chosen one is a raised pill.
class Segmented<V> extends StatelessWidget {
  const Segmented({
    super.key,
    required this.options,
    required this.value,
    required this.onChanged,
    this.onBand = false,
  });
  final List<(V, String, int?)> options;
  final V value;
  final ValueChanged<V> onChanged;

  /// Sitting across the header band's edge, as Activity's tabs do.
  final bool onBand;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 44,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: GT.dark
            ? const Color(0xFF141414)
            : (onBand ? GT.card : const Color(0xFFE9ECF1)),
        borderRadius: BorderRadius.circular(GT.control),
        border: Border.all(color: GT.cardBorder),
        boxShadow: onBand ? GT.cardShadow : const [],
      ),
      child: Row(
        children: [
          for (final (v, label, badge) in options)
            Expanded(
              child: Pressable(
                semantics: label,
                onTap: () {
                  if (v != value) {
                    Haptics.select();
                    onChanged(v);
                  }
                },
                child: AnimatedContainer(
                  duration: Duration(
                    milliseconds: Settings.instance.reduceMotion ? 0 : 200,
                  ),
                  curve: Curves.easeOut,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: v == value
                        ? (GT.dark
                              ? const Color(0xFF2A2A2A)
                              : (onBand ? GT.brandTint : GT.card))
                        : null,
                    borderRadius: BorderRadius.circular(9),
                    boxShadow: v == value && !GT.dark && !onBand
                        ? const [
                            BoxShadow(
                              color: Color(0x14000000),
                              blurRadius: 6,
                              offset: Offset(0, 2),
                            ),
                          ]
                        : const [],
                  ),
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            label,
                            maxLines: 1,
                            style: T
                                .body(
                                  weight: v == value
                                      ? FontWeight.w600
                                      : FontWeight.w500,
                                  color: v == value ? GT.ink : GT.ink2,
                                )
                                .copyWith(fontSize: 14),
                          ),
                        ),
                      ),
                      if (badge != null && badge > 0) ...[
                        const SizedBox(width: 6),
                        CountBadge(badge),
                      ],
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// A red count, as on the bottom navigation and Activity's tab.
class CountBadge extends StatelessWidget {
  const CountBadge(this.count, {super.key});
  final int count;
  @override
  Widget build(BuildContext context) => Container(
    constraints: const BoxConstraints(minWidth: 18),
    height: 18,
    padding: const EdgeInsets.symmetric(horizontal: 5),
    alignment: Alignment.center,
    decoration: BoxDecoration(
      color: const Color(0xFFDC2626),
      borderRadius: BorderRadius.circular(9),
    ),
    child: Text(
      count > 99 ? '99+' : '$count',
      style: T
          .label(color: Colors.white)
          .copyWith(letterSpacing: 0, fontSize: 11),
    ),
  );
}

/// A labelled text box.
class Field extends StatelessWidget {
  const Field({
    super.key,
    this.label,
    required this.controller,
    this.hint,
    this.keyboard,
    this.obscure = false,
    this.autofill,
    this.maxLines = 1,
    this.onChanged,
    this.error,
    this.suffix,
    this.action,
    this.onSubmitted,
    this.formatters,
    this.autofocus = false,
    this.capitalization = TextCapitalization.none,
    this.onBand = false,
  });

  /// Drawn straight on the band (sign in): a light field, light label, readable error.
  final bool onBand;
  final String? label;
  final TextEditingController controller;
  final String? hint;
  final TextInputType? keyboard;
  final bool obscure;
  final Iterable<String>? autofill;
  final int maxLines;
  final ValueChanged<String>? onChanged;
  final String? error;
  final Widget? suffix;
  final TextInputAction? action;
  final ValueChanged<String>? onSubmitted;
  final List<TextInputFormatter>? formatters;
  final bool autofocus;
  final TextCapitalization capitalization;

  @override
  Widget build(BuildContext context) {
    OutlineInputBorder b(Color c, double w) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(GT.control),
      borderSide: BorderSide(color: c, width: w),
    );
    // On the band the error is a lighter red, readable on navy.
    final danger = onBand ? const Color(0xFFFF9C9C) : GT.danger;
    final rest = onBand ? GT.bandInk : GT.cardBorder;
    final focus = onBand ? GT.bandInk : GT.brand;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (label != null) ...[
          Text(
            label!,
            style: T.secondary(
              weight: FontWeight.w600,
              color: onBand ? GT.bandInk.withValues(alpha: 0.85) : null,
            ),
          ),
          const SizedBox(height: 6),
        ],
        TextField(
          controller: controller,
          keyboardType: keyboard,
          obscureText: obscure,
          autofillHints: autofill,
          maxLines: obscure ? 1 : maxLines,
          minLines: 1,
          onChanged: onChanged,
          textInputAction: action,
          onSubmitted: onSubmitted,
          inputFormatters: formatters,
          autofocus: autofocus,
          textCapitalization: capitalization,
          style: T.body(color: onBand ? GT.bandInk : null),
          cursorColor: onBand ? GT.bandInk : GT.brand,
          decoration: InputDecoration(
            isDense: true,
            filled: true,
            // On the band: see-through, only a faint tint and an outline.
            fillColor: onBand
                ? GT.bandInk.withValues(alpha: 0.06)
                : (GT.dark ? const Color(0x0DFFFFFF) : GT.card),
            hintText: hint,
            hintStyle: T.body(
              color: onBand ? GT.bandInk.withValues(alpha: 0.4) : GT.ink3,
            ),
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 14,
              vertical: 15,
            ),
            enabledBorder: b(error == null ? rest : danger, 1),
            focusedBorder: b(error == null ? focus : danger, onBand ? 2.2 : 2),
            border: b(rest, 1),
            suffixIcon: suffix,
          ),
        ),
        if (error != null) ...[
          const SizedBox(height: 6),
          Text(error!, style: T.secondary(color: danger)),
        ],
      ],
    );
  }
}

/// A calm message for empty lists and problems, with at most one action.
class Notice extends StatelessWidget {
  const Notice({
    super.key,
    required this.title,
    this.body,
    this.action,
    this.onAction,
  });
  final String title;
  final String? body;
  final String? action;
  final VoidCallback? onAction;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(24, 40, 24, 40),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: T.title()),
        if (body != null) ...[
          const SizedBox(height: 8),
          Text(body!, style: T.body(color: GT.ink2)),
        ],
        if (action != null) ...[
          const SizedBox(height: 18),
          Button(action!, onTap: onAction, kind: ButtonKind.secondary),
        ],
      ],
    ),
  );
}

/// An empty line inside a card.
class EmptyLine extends StatelessWidget {
  const EmptyLine(this.text, {super.key});
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
    child: Text(text, style: T.secondary()),
  );
}

/// The shape of rows while they load, with a slow shimmer.
class Skeleton extends StatefulWidget {
  const Skeleton({super.key, this.rows = 3});
  final int rows;
  @override
  State<Skeleton> createState() => _SkeletonState();
}

class _SkeletonState extends State<Skeleton>
    with SingleTickerProviderStateMixin {
  late final _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  );

  @override
  void initState() {
    super.initState();
    if (!Settings.instance.reduceMotion) _c.repeat(reverse: true);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final base = GT.dark ? const Color(0x14FFFFFF) : const Color(0xFFE9ECF1);
    Widget bar(double w, double h) => Container(
      width: w,
      height: h,
      decoration: BoxDecoration(
        color: base,
        borderRadius: BorderRadius.circular(6),
      ),
    );
    return FadeTransition(
      opacity: Tween(begin: 0.55, end: 1.0).animate(_c),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(GT.margin, GT.gap, GT.margin, 0),
        child: CardBox(
          child: Column(
            children: [
              for (var i = 0; i < widget.rows; i++) ...[
                if (i > 0) const SizedBox(height: 18),
                Row(
                  children: [
                    bar(40, 40),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          bar(160, 13),
                          const SizedBox(height: 8),
                          bar(110, 11),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// A rounded tile with an AI's initial, in a soft tint. We never draw other companies' logos.
class AgentTile extends StatelessWidget {
  const AgentTile({
    super.key,
    required this.platform,
    this.faded = false,
    this.size = 40,
  });
  final String platform;
  final bool faded;
  final double size;
  @override
  Widget build(BuildContext context) {
    final letter = switch (platform) {
      'claude' => 'C',
      'chatgpt' => 'G',
      'grok' => 'X',
      _ => null,
    };
    return Opacity(
      opacity: faded ? 0.5 : 1,
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: GT.brandTint,
          borderRadius: BorderRadius.circular(GT.control),
        ),
        child: letter == null
            ? Icon(
                Icons.auto_awesome_rounded,
                size: size * 0.5,
                color: GT.brand,
              )
            : Text(
                letter,
                style: T
                    .heading(color: GT.brand)
                    .copyWith(fontWeight: FontWeight.w700),
              ),
      ),
    );
  }
}

/// Small text under a section.
class Hint extends StatelessWidget {
  const Hint(
    this.text, {
    super.key,
    this.color,
    this.padding = const EdgeInsets.fromLTRB(22, 8, 22, 0),
  });
  final String text;
  final Color? color;
  final EdgeInsets padding;
  @override
  Widget build(BuildContext context) => Padding(
    padding: padding,
    child: Text(text, style: T.secondary(color: color)),
  );
}
