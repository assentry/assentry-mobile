import 'dart:io' show Platform;

import 'package:flutter/material.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../../core/config.dart';
import '../../core/theme.dart';
import '../../data/api.dart';
import '../../data/auth.dart';
import '../../data/models.dart';
import '../../data/photo.dart';
import '../../data/push.dart';
import '../../data/settings.dart';
import '../../ui/avatar.dart';
import '../../ui/sheets.dart';
import '../../ui/template/app_page.dart';
import '../../ui/theme_tiles.dart';
import '../../ui/toast.dart';
import '../../ui/delete_account.dart';
import '../../ui/widgets.dart';

/// This phone's settings, and the person's rules for being reached when an agent waits on them.
/// Every setting applies the moment it changes. There is deliberately no "test ring": only the
/// Assentry service rings, and only for something really waiting.
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});
  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen>
    with WidgetsBindingObserver {
  ReachSettings? _reach;
  String? _reachError;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _loadReach();
    Push.instance.refreshStatus();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  // Coming back from the phone's settings: show the notification permission as it is now.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      Push.instance.refreshStatus().then((_) => Push.instance.register());
    }
  }

  Future<void> _loadReach() async {
    try {
      final r = await Api.instance.reach();
      if (mounted) setState(() => (_reach = r, _reachError = null));
    } on ApiError catch (e) {
      if (mounted) setState(() => _reachError = e.message);
    }
  }

  Future<void> _setReach(Map<String, dynamic> changes) async {
    try {
      final r = await Api.instance.setReach(changes);
      if (mounted) setState(() => _reach = r);
    } on ApiError catch (e) {
      Toast.show(e.message, error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([
        Settings.instance,
        Push.instance,
        Auth.instance,
      ]),
      builder: (context, _) => AppPage(
        title: 'Settings',
        subtitle: 'This phone, and how Assentry reaches you',
        showMenu: false,
        onRefresh: _loadReach,
        slivers: [
          Box(_photo(context)),
          Box(
            Padding(
              padding: const EdgeInsets.fromLTRB(22, GT.gap, 22, 10),
              child: Text('THEME', style: T.label()),
            ),
          ),
          const Box(ThemeTiles()),
          Box(
            CardGroup(
              children: [
                SwitchRow(
                  title: 'Haptics',
                  subtitle: 'A light tap when you press things',
                  value: Settings.instance.haptics,
                  onChanged: Settings.instance.setHaptics,
                ),
                SwitchRow(
                  title: 'Reduce motion',
                  subtitle: 'Fewer animations',
                  value: Settings.instance.reduceMotion,
                  onChanged: Settings.instance.setReduceMotion,
                ),
              ],
            ),
          ),
          Box(_notifications()),
          ..._reaching(context),
          Box(
            CardGroup(
              title: 'Account',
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
                    if (ok) await Auth.instance.signOut();
                  },
                ),
                RowTile(
                  title: 'Delete account',
                  subtitle: 'Your account and everything in it',
                  titleColor: GT.danger,
                  chevron: false,
                  leading: Icon(Icons.person_remove_outlined, color: GT.danger),
                  onTap: () => deleteAccount(context),
                ),
              ],
            ),
          ),
          Box(
            FutureBuilder(
              future: PackageInfo.fromPlatform(),
              builder: (_, snap) => Hint(
                '${Config.appName} ${snap.data?.version ?? ''} (${snap.data?.buildNumber ?? ''})'
                '${Config.isLocal ? '\nUsing ${Config.apiBase}' : ''}',
                color: GT.ink3,
                padding: const EdgeInsets.fromLTRB(22, 20, 22, 0),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _photo(BuildContext context) {
    final has = Auth.instance.person?.avatar != null;
    Future<void> run(Future<void> Function() f, String done) async {
      try {
        await f();
        Toast.show(done);
      } on _Cancelled {
        return;
      } on ApiError catch (e) {
        Toast.show(e.message, error: true);
      } catch (_) {
        Toast.show("Couldn't use that photo. Try another.", error: true);
      }
    }

    return CardGroup(
      title: 'Your photo',
      note: 'Shown in this app only. Sites never receive it.',
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
          child: Row(
            children: [
              const PersonAvatar(size: 64, onBand: false),
              const SizedBox(width: 16),
              Expanded(
                child: Text(
                  has
                      ? 'Your photo'
                      : 'Your initials show until you add a photo.',
                  style: T.secondary(),
                ),
              ),
            ],
          ),
        ),
        RowTile(
          title: 'Take a photo',
          leading: Icon(Icons.photo_camera_outlined, color: GT.brand),
          onTap: () => run(() async {
            if (!await Photo.change(camera: true)) throw const _Cancelled();
          }, 'Photo updated'),
        ),
        RowTile(
          title: 'Choose a photo',
          leading: Icon(Icons.photo_library_outlined, color: GT.brand),
          onTap: () => run(() async {
            if (!await Photo.change(camera: false)) throw const _Cancelled();
          }, 'Photo updated'),
        ),
        if (has)
          RowTile(
            title: 'Remove photo',
            titleColor: GT.danger,
            chevron: false,
            leading: Icon(Icons.delete_outline_rounded, color: GT.danger),
            onTap: () async {
              final ok = await confirmAction(
                context,
                title: 'Remove your photo?',
                body: 'Your initials show instead.',
                action: 'Remove',
              );
              if (ok) await run(Photo.remove, 'Photo removed');
            },
          ),
      ],
    );
  }

  Widget _notifications() {
    final p = Push.instance;
    if (!Platform.isIOS) {
      return const CardGroup(
        title: 'Notifications',
        children: [
          RowTile(
            title: 'While Assentry is open',
            subtitle: 'Assentry shows what your agents are waiting on while the app is open.',
          ),
        ],
      );
    }
    final (subtitle, action) = switch (p.status) {
      'authorized' || 'provisional' => (
        'On. Assentry can tell you when an agent is waiting on you.',
        null,
      ),
      'denied' => (
        'Off. Turn them on in your phone settings so Assentry can reach you.',
        'Open phone settings',
      ),
      _ => (
        'Let Assentry tell you when an agent is waiting on you.',
        'Turn on',
      ),
    };
    return CardGroup(
      title: 'Notifications',
      children: [
        RowTile(
          title: 'Notifications',
          subtitle: subtitle,
          trailing: StatusChip(
            p.allowed ? 'On' : 'Off',
            tone: p.allowed ? Tone.success : Tone.neutral,
          ),
          chevron: false,
        ),
        if (action != null)
          RowTile(
            title: action,
            titleColor: GT.brand,
            onTap: () async {
              if (p.status == 'denied') {
                await p.openSettings();
              } else {
                await p.requestPermission();
                await p.register();
              }
            },
          ),
      ],
    );
  }

  // ---- Reaching you ----

  static const _notifyChoices = [1, 2, 5, 10];
  static const _urgentChoices = [5, 10, 15, 30, 60];
  static const _ringChoices = [10, 20, 30, 60];
  static const _emailChoices = [30, 60, 120, 240];

  static String _mins(int m) => m < 60
      ? (m == 1 ? '1 minute' : '$m minutes')
      : (m == 60 ? '1 hour' : '${m ~/ 60} hours');

  Future<void> _pickMinutes(
    String title,
    String key,
    int current,
    List<int> choices,
  ) async {
    final all = {...choices, current}.toList()..sort();
    final v = await pickOne<int>(
      context,
      title: title,
      selected: current,
      options: [for (final m in all) PickOption(m, 'After ${_mins(m)}')],
    );
    if (v != null && v != current) await _setReach({key: v});
  }

  Future<String?> _pickTime(String? current, String title) async {
    final parts = (current ?? '22:00').split(':');
    final t = await showTimePicker(
      context: context,
      helpText: title,
      initialTime: TimeOfDay(
        hour: int.parse(parts[0]),
        minute: int.parse(parts[1]),
      ),
    );
    if (t == null) return null;
    return '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
  }

  String _clock(String hhmm) {
    final p = hhmm.split(':');
    return TimeOfDay(
      hour: int.parse(p[0]),
      minute: int.parse(p[1]),
    ).format(context);
  }

  List<Widget> _reaching(BuildContext context) {
    final r = _reach;
    const intro =
        'When an agent is waiting on you, Assentry reaches you step by step, using these rules. Nobody can ring you on demand, not even your agents: only Assentry does, and only for something really waiting.';
    if (r == null) {
      return [
        Box(
          CardGroup(
            title: 'Reaching you',
            intro: intro,
            children: [
              _reachError == null
                  ? const EmptyLine('Loading…')
                  : RowTile(
                      title: "Couldn't load these settings.",
                      subtitle: _reachError,
                      onTap: _loadReach,
                    ),
            ],
          ),
        ),
      ];
    }
    final quiet = r.quietStart != null && r.quietEnd != null;
    return [
      Box(
        CardGroup(
          title: 'Reaching you',
          intro: intro,
          children: [
            RowTile(
              title: 'Notify me',
              subtitle: 'After ${_mins(r.notifyAfter)}',
              onTap: () => _pickMinutes(
                'Notify me',
                'notifyAfter',
                r.notifyAfter,
                _notifyChoices,
              ),
            ),
            RowTile(
              title: 'Notify me again, as urgent',
              subtitle:
                  'After ${_mins(r.urgentAfter)}. Can show through Focus. Held back in quiet hours.',
              onTap: () => _pickMinutes(
                'Urgent notification',
                'urgentAfter',
                r.urgentAfter,
                _urgentChoices,
              ),
            ),
            SwitchRow(
              title: 'Ring this phone',
              subtitle: 'Rings like a call when something is still waiting. Never in quiet hours, and at most 3 times a day per agent.',
              value: r.ring,
              onChanged: (v) => _setReach({'ring': v}),
            ),
            if (r.ring)
              RowTile(
                title: 'Ring',
                subtitle: 'After ${_mins(r.ringAfter)}',
                onTap: () => _pickMinutes(
                  'Ring',
                  'ringAfter',
                  r.ringAfter,
                  _ringChoices,
                ),
              ),
            SwitchRow(
              title: 'Email me',
              subtitle:
                  'As a last step, to ${Auth.instance.person?.email ?? 'your email'}',
              value: r.email,
              onChanged: (v) => _setReach({'email': v}),
            ),
            if (r.email)
              RowTile(
                title: 'Email',
                subtitle: 'After ${_mins(r.emailAfter)}',
                onTap: () => _pickMinutes(
                  'Email',
                  'emailAfter',
                  r.emailAfter,
                  _emailChoices,
                ),
              ),
          ],
        ),
      ),
      Box(
        CardGroup(
          title: 'Quiet hours',
          note: 'In quiet hours you still get quiet notifications, but nothing urgent and no rings.',
          children: [
            SwitchRow(
              title: 'Quiet hours',
              value: quiet,
              onChanged: (v) => _setReach(
                v
                    ? {'quietStart': '22:00', 'quietEnd': '07:00'}
                    : {'quietStart': null, 'quietEnd': null},
              ),
            ),
            if (quiet) ...[
              RowTile(
                title: 'From',
                subtitle: _clock(r.quietStart!),
                onTap: () async {
                  final t = await _pickTime(r.quietStart, 'Quiet hours start');
                  if (t != null) {
                    await _setReach({'quietStart': t, 'quietEnd': r.quietEnd});
                  }
                },
              ),
              RowTile(
                title: 'To',
                subtitle: _clock(r.quietEnd!),
                onTap: () async {
                  final t = await _pickTime(r.quietEnd, 'Quiet hours end');
                  if (t != null) {
                    await _setReach({
                      'quietStart': r.quietStart,
                      'quietEnd': t,
                    });
                  }
                },
              ),
            ],
          ],
        ),
      ),
      if (r.agents.isNotEmpty)
        Box(
          CardGroup(
            title: 'Each agent',
            note: 'Muted agents never notify or ring you. Their requests still wait for you in the app.',
            children: [
              for (final a in r.agents)
                RowTile(
                  leading: AgentTile(platform: a.platform, size: 34),
                  title: a.name,
                  subtitle: a.muted
                      ? 'Muted'
                      : (a.mayRing
                            ? 'Notifies, and may ring'
                            : 'Notifies only, never rings'),
                  onTap: () async {
                    final v = await pickOne<String>(
                      context,
                      title: a.name,
                      selected: a.muted
                          ? 'muted'
                          : (a.mayRing ? 'ring' : 'notify'),
                      options: const [
                        PickOption('ring', 'Notifies, and may ring'),
                        PickOption('notify', 'Notifies only, never rings'),
                        PickOption('muted', 'Muted'),
                      ],
                    );
                    if (v == null) return;
                    await _setReach({
                      'agents': [
                        {
                          'id': a.id,
                          'muted': v == 'muted',
                          if (v != 'muted') 'mayRing': v == 'ring',
                        },
                      ],
                    });
                  },
                ),
            ],
          ),
        ),
    ];
  }
}

class _Cancelled implements Exception {
  const _Cancelled();
}
