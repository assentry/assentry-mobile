import 'package:flutter/material.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/config.dart';
import '../../core/theme.dart';
import '../../data/api.dart';
import '../../data/auth.dart';
import '../../data/photo.dart';
import '../../screens/settings/settings_screen.dart';
import '../avatar.dart';
import '../nav.dart';
import '../sheets.dart';
import '../theme_tiles.dart';
import '../toast.dart';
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
            child: SafeArea(
              child: ListenableBuilder(
                listenable: Auth.instance,
                builder: (context, _) {
                  final person = Auth.instance.person;
                  return ListView(
                    padding: const EdgeInsets.only(bottom: 24),
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
                        child: Row(
                          children: [
                            Pressable(
                              semantics: 'Change your photo',
                              onTap: () => _photoOptions(context),
                              child: Stack(
                                children: [
                                  const PersonAvatar(size: 56, onBand: false),
                                  Positioned(
                                    right: 0,
                                    bottom: 0,
                                    child: Container(
                                      padding: const EdgeInsets.all(3),
                                      decoration: BoxDecoration(
                                        color: GT.brand,
                                        shape: BoxShape.circle,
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
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    (person?.name?.isNotEmpty ?? false)
                                        ? person!.name!
                                        : 'Your account',
                                    style: T.heading(),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    person?.email ?? '',
                                    style: T.secondary(),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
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
                            title: 'Settings',
                            leading: Icon(Icons.tune_rounded, color: GT.brand),
                            onTap: () => go(const SettingsScreen()),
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
                      Padding(
                        padding: const EdgeInsets.fromLTRB(22, GT.gap, 22, 10),
                        child: Text('THEME', style: T.label()),
                      ),
                      ThemeTiles(onPicked: close),
                      const SizedBox(height: 20),
                      FutureBuilder(
                        future: PackageInfo.fromPlatform(),
                        builder: (_, snap) => Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 22),
                          child: Text(
                            '${Config.appName} ${snap.data?.version ?? ''}\nOpen source under the MIT licence',
                            style: T.secondary(color: GT.ink3),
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
      ),
    );
  }
}

/// Take, choose or remove the photo.
Future<void> _photoOptions(BuildContext context) async {
  final has = Auth.instance.person?.avatar != null;
  final choice = await pickOne<String>(
    context,
    title: 'Your photo',
    options: [
      const PickOption('camera', 'Take a photo'),
      const PickOption('library', 'Choose a photo'),
      if (has) const PickOption('remove', 'Remove photo'),
    ],
  );
  if (choice == null) return;
  try {
    if (choice == 'remove') {
      await Photo.remove();
      Toast.show('Photo removed');
    } else if (await Photo.change(camera: choice == 'camera')) {
      Toast.show('Photo updated');
    }
  } on ApiError catch (e) {
    Toast.show(e.message, error: true);
  } catch (_) {
    Toast.show("Couldn't use that photo. Try another.", error: true);
  }
}
