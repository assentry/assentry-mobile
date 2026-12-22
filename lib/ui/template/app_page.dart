import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../brand.dart';
import '../../core/theme.dart';
import '../../data/store.dart';
import '../nav.dart';
import '../texture.dart';
import '../widgets.dart';
import 'menu_sheet.dart';

/// The one page template (docs/UX.md, section 4). Every screen is an [AppPage]:
///
///   [A or back]  Title                      [actions] (photo)    header band, fixed
///                Subtitle
///      [ lead, across the band's edge, optional ]                fixed
///   content                                                      the only part that scrolls
///   action bar (optional, e.g. Save)                             fixed
///   bottom navigation                                            from AppShell
class AppPage extends StatelessWidget {
  const AppPage({
    super.key,
    required this.title,
    required this.subtitle,
    this.lead,
    this.actions = const [],
    this.slivers = const [],
    this.bottomBar,
    this.controller,
    this.onRefresh,
    this.brand = false,
  });

  /// The Assentry logo top left, above the title: the home page (Overview) only.
  final bool brand;

  /// Every page has a title and a subtitle. Both are required so no screen ships without them.
  final String title;
  final String subtitle;

  /// The one thing that matters most on this page, across the band's lower edge.
  final Widget? lead;
  final List<Widget> actions;
  final List<Widget> slivers;
  final Widget? bottomBar;
  final ScrollController? controller;
  final Future<void> Function()? onRefresh;

  static Future<R?> open<R>(BuildContext context, Widget page, {String? id}) =>
      Nav.open<R>(context, page, id: id);

  @override
  Widget build(BuildContext context) {
    Widget scroll = CustomScrollView(
      controller: controller,
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      physics: const AlwaysScrollableScrollPhysics(
        parent: BouncingScrollPhysics(),
      ),
      slivers: [
        ListenableBuilder(
          listenable: Store.instance,
          builder: (_, _) => SliverToBoxAdapter(
            child: Store.instance.offline
                ? const _OfflineBar()
                : const SizedBox.shrink(),
          ),
        ),
        ...slivers,
        const SliverToBoxAdapter(child: SizedBox(height: 32)),
      ],
    );
    if (onRefresh != null) {
      scroll = RefreshIndicator(
        color: GT.brand,
        backgroundColor: GT.card,
        onRefresh: onRefresh!,
        child: scroll,
      );
    }

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light.copyWith(
        statusBarColor: Colors.transparent,
      ),
      child: Material(
        color: GT.page,
        child: GestureDetector(
          // Tapping outside a text box closes the keyboard, everywhere.
          onTap: () => FocusManager.instance.primaryFocus?.unfocus(),
          behavior: HitTestBehavior.translucent,
          child: Column(
            children: [
              _Header(
                title: title,
                subtitle: subtitle,
                actions: actions,
                brand: brand,
              ),
              if (lead != null)
                // The lead straddles the band's lower edge: its top half sits on band colour.
                Stack(
                  children: [
                    Positioned(
                      left: 0,
                      right: 0,
                      top: 0,
                      height: 24,
                      child: ColoredBox(color: GT.band),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: GT.margin,
                      ),
                      child: lead,
                    ),
                  ],
                ),
              Expanded(child: scroll),
              if (bottomBar != null)
                Container(
                  decoration: BoxDecoration(
                    color: GT.page,
                    border: Border(top: BorderSide(color: GT.rule)),
                  ),
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
                  child: bottomBar,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({
    required this.title,
    required this.subtitle,
    required this.actions,
    this.brand = false,
  });
  final String title;
  final String subtitle;
  final List<Widget> actions;
  final bool brand;

  /// The page's title and the line under it, on the band.
  Widget _titles() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    mainAxisSize: MainAxisSize.min,
    children: [
      Semantics(
        header: true,
        child: Text(
          title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: T.title(color: GT.bandInk),
        ),
      ),
      const SizedBox(height: 2),
      Text(
        subtitle,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: T.subtitle(color: GT.bandInk.withValues(alpha: 0.7)),
      ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    // A back button only on pages opened on top of something, never on a tab's own page.
    final canPop = !(ModalRoute.of(context)?.isFirst ?? true);
    return Container(
      color: GT.band,
      child: Stack(
        children: [
          const Positioned.fill(child: GridTexture()),
          Padding(
            padding: EdgeInsets.fromLTRB(16, top + 10, 16, 20),
            child: brand
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // The logo top left; the menu on the same line, on the right.
                      Row(
                        children: [
                          Semantics(
                            label: 'Assentry',
                            child: const ExcludeSemantics(
                              child: Wordmark(size: 22),
                            ),
                          ),
                          const Spacer(),
                          for (final a in actions) ...[
                            a,
                            const SizedBox(width: 8),
                          ],
                          RoundIcon(
                            icon: Icons.menu_rounded,
                            label: 'Menu',
                            onTap: () => MenuSheet.show(context),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      _titles(),
                    ],
                  )
                : Row(
                    children: [
                      // A back button only on pages opened on top of something; tab pages start with the title.
                      if (canPop) ...[
                        RoundIcon(
                          icon: Icons.arrow_back_rounded,
                          label: 'Back',
                          onTap: () => Navigator.of(context).maybePop(),
                        ),
                        const SizedBox(width: 12),
                      ],
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Semantics(
                              header: true,
                              child: Text(
                                title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: T.title(color: GT.bandInk),
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              subtitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: T.subtitle(
                                color: GT.bandInk.withValues(alpha: 0.7),
                              ),
                            ),
                          ],
                        ),
                      ),
                      for (final a in actions) ...[const SizedBox(width: 8), a],
                      // The one menu button, on every page: pages can't remove or add their own.
                      const SizedBox(width: 8),
                      RoundIcon(
                        icon: Icons.menu_rounded,
                        label: 'Menu',
                        onTap: () => MenuSheet.show(context),
                      ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}

/// A round button on the header band (back, page actions).
class RoundIcon extends StatelessWidget {
  const RoundIcon({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
  });
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Pressable(
    semantics: label,
    onTap: onTap,
    child: Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: GT.bandInk.withValues(alpha: 0.12),
      ),
      child: Icon(icon, color: GT.bandInk, size: 22),
    ),
  );
}

class _OfflineBar extends StatelessWidget {
  const _OfflineBar();
  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.fromLTRB(GT.margin, 12, GT.margin, 0),
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
    decoration: BoxDecoration(
      color: GT.warnBg,
      borderRadius: BorderRadius.circular(GT.control),
    ),
    child: Row(
      children: [
        Icon(Icons.cloud_off_rounded, size: 18, color: GT.warn),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            'No connection. Showing what was last loaded.',
            style: T.secondary(color: GT.warn),
          ),
        ),
      ],
    ),
  );
}

/// A sliver wrapper for plain widgets.
class Box extends StatelessWidget {
  const Box(this.child, {super.key});
  final Widget child;
  @override
  Widget build(BuildContext context) => SliverToBoxAdapter(child: child);
}
