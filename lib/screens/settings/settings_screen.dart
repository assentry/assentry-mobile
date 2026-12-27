import 'dart:io' show Platform;

import 'package:flutter/material.dart';

import '../../core/haptics.dart';
import '../../core/theme.dart';
import '../../data/api.dart';
import '../../data/auth.dart';
import '../../data/models.dart';
import '../../data/push.dart';
import '../../data/ring.dart';
import '../../data/settings.dart';
import '../../ui/sheets.dart';
import '../../ui/template/app_page.dart';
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
    _checkFullScreen();
  }

  /// Android 14 and later: whether rings may show full screen (the person's say-so, once).
  bool _fullScreen = true;
  Future<void> _checkFullScreen() async {
    final ok = await Ringer.canFullScreen();
    if (mounted) setState(() => _fullScreen = ok);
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
      _checkFullScreen();
    }
  }

  Future<void> _loadReach() async {
    try {
      final r = await Api.instance.reach();
      await Settings.instance.setRingTone(r.ringTone);
      if (mounted) setState(() => (_reach = r, _reachError = null));
    } on ApiError catch (e) {
      if (mounted) setState(() => _reachError = e.message);
    }
  }

  static String _activityWords(String v) => switch (v) {
    'all' => 'Everything',
    'off' => 'Nothing',
    _ => 'What matters',
  };

  Future<void> _setReach(Map<String, dynamic> changes) async {
    try {
      final r = await Api.instance.setReach(changes);
      await Settings.instance.setRingTone(r.ringTone);
      if (mounted) setState(() => _reach = r);
      Toast.show('Saved');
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
        subtitle: 'This phone, and your alerts',
        onRefresh: _loadReach,
        slivers: [
          Box(
            CardGroup(
              children: [
                SwitchRow(
                  title: 'Haptics',
                  subtitle: 'A light tap when you press things',
                  value: Settings.instance.haptics,
                  onChanged: (v) {
                    Settings.instance.setHaptics(v);
                    Toast.show(v ? 'Haptics on' : 'Haptics off', log: false);
                  },
                ),
                SwitchRow(
                  title: 'Reduce motion',
                  subtitle: 'Fewer animations',
                  value: Settings.instance.reduceMotion,
                  onChanged: (v) {
                    Settings.instance.setReduceMotion(v);
                    Toast.show(
                      v ? 'Reduce motion on' : 'Reduce motion off',
                      log: false,
                    );
                  },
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
                    if (ok) {
                      await Auth.instance.signOut();
                      Toast.show('Signed out');
                    }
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
        ],
      ),
    );
  }

  Widget _notifications() {
    final p = Push.instance;
    if (!Platform.isIOS) {
      return CardGroup(
        title: 'Notifications',
        children: [
          RowTile(
            title: 'Full-screen rings',
            subtitle: _fullScreen
                ? 'A ring shows what is needed over the lock screen.'
                : 'Allow it once in your phone settings.',
            chevron: !_fullScreen,
            trailing: StatusChip(
              _fullScreen ? 'On' : 'Off',
              tone: _fullScreen ? Tone.success : Tone.neutral,
            ),
            onTap: _fullScreen ? null : Ringer.openFullScreenSettings,
          ),
        ],
      );
    }
    return CardGroup(
      title: 'Notifications',
      children: [
        SwitchRow(
          title: 'Notifications',
          subtitle: p.status == 'denied' && Settings.instance.notifications
              ? 'Blocked in your phone settings. Switch on to open them.'
              : 'When an agent is waiting on you.',
          value: p.on,
          onChanged: p.setOn,
        ),
      ],
    );
  }

  // ---- Reaching you ----

  static const _notifyChoices = [1, 2, 5, 10];

  /// Ringing: a minute in, then every 1, 2, 3 or 5 minutes until 10 minutes.
  static const _ringEveryChoices = [1, 2, 3, 5];
  static int _ringsFor(int every) => (10 - 1) ~/ every + 1;
  static String _every(int m) => m == 1 ? 'Every minute' : 'Every $m minutes';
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

  /// Each tone plays as it is tapped, so the sheet stays open to compare them.
  Future<void> _pickTone(String current) async {
    var chosen = current;
    await showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      backgroundColor: GT.dark ? const Color(0xFF111111) : GT.page,
      builder: (c) => StatefulBuilder(
        builder: (c, redraw) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(0, 14, 0, 8),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('Ring tone', style: T.heading()),
                const SizedBox(height: 6),
                for (final tone in ringTones.entries)
                  ListTile(
                    title: Text(tone.value, style: T.body()),
                    trailing: tone.key == chosen
                        ? Icon(Icons.check_rounded, color: GT.brand)
                        : null,
                    onTap: () {
                      Haptics.select();
                      redraw(() => chosen = tone.key);
                      Ringer.preview(tone.key);
                    },
                  ),
              ],
            ),
          ),
        ),
      ),
    );
    await Ringer.stop();
    if (chosen != current) await _setReach({'ringTone': chosen});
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
    if (r == null) {
      return [
        Box(
          CardGroup(
            title: 'Alerts and ringing',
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
          title: 'Alerts and ringing',
          children: [
            RowTile(
              title: 'Notify me',
              subtitle: 'After ${_mins(r.notifyAfter)}',
              trailing: Tooltip(
                message: 'When an agent is waiting on you, Assentry reaches you step by step, using these rules. Nobody can ring you on demand, not even your agents: only Assentry does, and only for something really waiting.',
                triggerMode: TooltipTriggerMode.tap,
                showDuration: const Duration(seconds: 8),
                margin: const EdgeInsets.symmetric(horizontal: 24),
                child: Padding(
                  padding: const EdgeInsets.all(6),
                  child: Icon(
                    Icons.info_outline_rounded,
                    size: 20,
                    color: GT.ink3,
                  ),
                ),
              ),
              onTap: () => _pickMinutes(
                'Notify me',
                'notifyAfter',
                r.notifyAfter,
                _notifyChoices,
              ),
            ),
            SwitchRow(
              title: 'Ring this phone',
              subtitle: 'Like a call, if still waiting.',
              value: r.ring,
              onChanged: (v) => _setReach({'ring': v}),
            ),
            if (r.ring)
              RowTile(
                title: 'Ring',
                subtitle:
                    '${_every(r.ringEvery)}, ${_ringsFor(r.ringEvery)} rings in 10 minutes',
                onTap: () async {
                  final v = await pickOne<int>(
                    context,
                    title: 'Ring',
                    selected: r.ringEvery,
                    options: [
                      for (final m in _ringEveryChoices)
                        PickOption(
                          m,
                          _every(m),
                          subtitle: 'From a minute in, ${_ringsFor(m)} rings',
                        ),
                    ],
                  );
                  if (v != null && v != r.ringEvery) {
                    await _setReach({'ringEvery': v});
                  }
                },
              ),
            if (r.ring && Platform.isIOS)
              RowTile(
                title: 'Ring tone',
                subtitle: ringTones[r.ringTone] ?? 'Chime',
                onTap: () => _pickTone(r.ringTone),
              ),
            SwitchRow(
              title: 'Email me',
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
      Box(
        CardGroup(
          title: 'What your agents do',
          note: 'Being told what happened, when nothing is waiting on you. This never rings.',
          children: [
            RowTile(
              title: 'Tell me',
              subtitle: _activityWords(r.activity),
              onTap: () async {
                final v = await pickOne<String>(
                  context,
                  title: 'Tell me',
                  selected: r.activity,
                  options: const [
                    PickOption(
                      'important',
                      'What matters',
                      subtitle: 'Sign-ins, and permission given or taken away',
                    ),
                    PickOption(
                      'all',
                      'Everything',
                      subtitle: 'Including the routine checks agents make',
                    ),
                    PickOption(
                      'off',
                      'Nothing',
                      subtitle: 'Only what needs you',
                    ),
                  ],
                );
                if (v != null && v != r.activity) {
                  await _setReach({'activity': v});
                }
              },
            ),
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
