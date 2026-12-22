import 'dart:io' show Platform;

import 'package:flutter/material.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/config.dart';
import '../../core/theme.dart';
import '../../data/auth.dart';
import '../../data/push.dart';
import '../../data/settings.dart';
import '../../screens/agents/agents_screen.dart';
import '../../screens/settings/settings_screen.dart';
import '../avatar.dart';
import '../nav.dart';
import '../sheets.dart';
import '../texture.dart';
import '../theme_tiles.dart';
import '../change_photo.dart';
import '../delete_account.dart';
import '../widgets.dart';

/// The menu behind the person's photo or initials (docs/UX.md, section 6). Slides in from the
/// right; tapping outside or swiping it right closes it. It has no close button.
abstract final class MenuSheet {
  static Future<void> show(BuildContext context) {
    return showGeneralDialog(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Close menu',
      barrierColor: const Color(0x66000000),
      transitionDuration: const Duration(milliseconds: 240),
      pageBuilder: (ctx, _, _) => const _Menu(),
      transitionBuilder: (ctx, anim, _, child) => SlideTransition(
        position: Tween(
          begin: const Offset(1, 0),
          end: Offset.zero,
        ).animate(CurvedAnimation(parent: anim, curve: Curves.easeOutCubic)),
        child: child,
      ),
    );
  }
}

/// Opens a page on the website in the in-app browser, not by leaving the app.
Future<void> openWeb(String url) => launchUrl(
  Uri.parse(url),
  mode: LaunchMode.inAppBrowserView,
).catchError((_) => false);

class _Menu extends StatelessWidget {
  const _Menu();

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final panel = width * 0.86 > 360 ? 360.0 : width * 0.86;
    void close() => Navigator.of(context).pop();

    void go(Widget page) {
      close();
      final nav = Nav.current;
      if (nav != null) Nav.open(nav.context, page);
    }

    return Align(
      alignment: Alignment.centerRight,
      child: GestureDetector(
        onHorizontalDragEnd: (d) {
          if ((d.primaryVelocity ?? 0) > 200) close();
        },
        child: Material(
          color: GT.dark ? const Color(0xFF0B0B0B) : GT.page,
          child: SizedBox(
            width: panel,
            height: double.infinity,
            child: ListenableBuilder(
              listenable: Auth.instance,
              builder: (context, _) {
                final person = Auth.instance.person;
                final top = MediaQuery.paddingOf(context).top;
                return Column(
                  children: [
                    Expanded(
                      child: ListView(
                        // No rubber band: the header never pulls away, and a list that fits doesn't move.
                        physics: const ClampingScrollPhysics(),
                        padding: const EdgeInsets.only(bottom: 24),
                        children: [
                          // The header band, as on every page: band colour and grid, behind the status bar.
                          Container(
                            color: GT.band,
                            child: Stack(
                              children: [
                                const Positioned.fill(child: GridTexture()),
                                Padding(
                                  padding: EdgeInsets.fromLTRB(
                                    20,
                                    top + 20,
                                    20,
                                    22,
                                  ),
                                  child: Row(
                                    children: [
                                      Pressable(
                                        semantics: 'Change your photo',
                                        onTap: () => changePhoto(context),
                                        child: Stack(
                                          children: [
                                            const PersonAvatar(
                                              size: 56,
                                              onBand: true,
                                            ),
                                            Positioned(
                                              right: 0,
                                              bottom: 0,
                                              child: Container(
                                                padding: const EdgeInsets.all(
                                                  3,
                                                ),
                                                decoration: BoxDecoration(
                                                  color: GT.brand,
                                                  shape: BoxShape.circle,
                                                  border: Border.all(
                                                    color: GT.band,
                                                    width: 1.5,
                                                  ),
                                                ),
                                                child: Icon(
                                                  Icons.photo_camera_rounded,
                                                  size: 13,
                                                  color: GT.onBrand,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      const SizedBox(width: 14),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              (person?.name?.isNotEmpty ??
                                                      false)
                                                  ? person!.name!
                                                  : 'Your account',
                                              style: T.heading(
                                                color: GT.bandInk,
                                              ),
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                            const SizedBox(height: 2),
                                            Text(
                                              person?.email ?? '',
                                              style: T.secondary(
                                                color: GT.bandInk.withValues(
                                                  alpha: 0.7,
                                                ),
                                              ),
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                          CardGroup(
                            children: [
                              RowTile(
                                title: 'Connect an agent',
                                leading: Icon(
                                  Icons.add_link_rounded,
                                  color: GT.brand,
                                ),
                                onTap: () {
                                  final page = Nav.current?.context;
                                  close();
                                  if (page != null && page.mounted) {
                                    ConnectSheet.show(page);
                                  }
                                },
                              ),
                              RowTile(
                                title: 'Your profile',
                                leading: Icon(
                                  Icons.person_outline_rounded,
                                  color: GT.brand,
                                ),
                                onTap: () {
                                  close();
                                  Nav.goTab(Nav.profile);
                                },
                              ),
                              // The same switch as in Settings.
                              if (Platform.isIOS)
                                ListenableBuilder(
                                  listenable: Listenable.merge([
                                    Push.instance,
                                    Settings.instance,
                                  ]),
                                  builder: (_, _) => RowTile(
                                    title: 'Notifications',
                                    leading: Icon(
                                      Icons.notifications_none_rounded,
                                      color: GT.brand,
                                    ),
                                    chevron: false,
                                    trailing: Switch.adaptive(
                                      value: Push.instance.on,
                                      activeTrackColor: GT.success,
                                      onChanged: Push.instance.setOn,
                                    ),
                                  ),
                                ),
                              RowTile(
                                title: 'Settings',
                                leading: Icon(
                                  Icons.tune_rounded,
                                  color: GT.brand,
                                ),
                                onTap: () => go(const SettingsScreen()),
                              ),
                            ],
                          ),
                          CardGroup(
                            children: [
                              Builder(
                                builder: (c) => RowTile(
                                  title: 'Share Assentry',
                                  leading: Icon(
                                    Icons.share_rounded,
                                    color: GT.brand,
                                  ),
                                  onTap: () {
                                    final box =
                                        c.findRenderObject() as RenderBox?;
                                    SharePlus.instance.share(
                                      ShareParams(
                                        text: Config.web('/'),
                                        sharePositionOrigin: box == null
                                            ? null
                                            : box.localToGlobal(Offset.zero) &
                                                  box.size,
                                      ),
                                    );
                                  },
                                ),
                              ),
                              RowTile(
                                title: 'Privacy',
                                leading: Icon(
                                  Icons.lock_outline_rounded,
                                  color: GT.brand,
                                ),
                                onTap: () => openWeb(Config.web('/privacy')),
                              ),
                              RowTile(
                                title: 'Terms',
                                leading: Icon(
                                  Icons.description_outlined,
                                  color: GT.brand,
                                ),
                                onTap: () => openWeb(Config.web('/terms')),
                              ),
                              RowTile(
                                title: 'Contact us',
                                subtitle: Config.contactEmail,
                                leading: Icon(
                                  Icons.mail_outline_rounded,
                                  color: GT.brand,
                                ),
                                onTap: () => launchUrl(
                                  Uri.parse('mailto:${Config.contactEmail}'),
                                ),
                              ),
                            ],
                          ),
                          CardGroup(
                            children: [
                              RowTile(
                                title: 'Sign out',
                                titleColor: GT.danger,
                                chevron: false,
                                leading: Icon(
                                  Icons.power_settings_new_rounded,
                                  color: GT.danger,
                                ),
                                onTap: () async {
                                  final ok = await confirmAction(
                                    context,
                                    title: 'Sign out?',
                                    body: 'This phone stops showing your account and stops being reached when an agent needs you.',
                                    action: 'Sign out',
                                  );
                                  if (!ok) return;
                                  if (context.mounted) close();
                                  await Auth.instance.signOut();
                                },
                              ),
                              RowTile(
                                title: 'Delete account',
                                subtitle: 'Your account and everything in it',
                                titleColor: GT.danger,
                                chevron: false,
                                leading: Icon(
                                  Icons.person_remove_outlined,
                                  color: GT.danger,
                                ),
                                onTap: () => deleteAccount(context),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    // Theme, then the version and licence, stay at the very bottom of the panel.
                    const SizedBox(height: 10),
                    const ThemeTiles(),
                    Padding(
                      // Low, just clear of the home indicator (the safe area is taller than it needs).
                      padding: EdgeInsets.fromLTRB(
                        22,
                        12,
                        22,
                        (MediaQuery.paddingOf(context).bottom - 14).clamp(
                          10.0,
                          double.infinity,
                        ),
                      ),
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: FutureBuilder(
                          future: PackageInfo.fromPlatform(),
                          builder: (_, snap) => Text(
                            'Open source. Version: ${snap.data?.version ?? ''}',
                            style: T.secondary(color: GT.ink3),
                          ),
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}
