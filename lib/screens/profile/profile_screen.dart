import 'package:flutter/material.dart';

import '../../core/haptics.dart';
import '../../core/theme.dart';
import '../../data/api.dart';
import '../../data/models.dart';
import '../../data/store.dart';
import '../../ui/nav.dart';
import '../../ui/scroll_to_top.dart';
import '../../ui/sheets.dart';
import '../../ui/template/app_page.dart';
import '../../ui/toast.dart';
import '../../ui/widgets.dart';
import 'add_detail_screen.dart';
import 'detail_parts.dart';
import 'value_input.dart';

/// The website's profile as one form: every detail is edited in place, with an Approved switch
/// at the end of its row. Changes wait for Save, like the website's "Save your data";
/// files upload straight away.
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});
  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> with ScrollToTop {
  @override
  int get tabIndex => Nav.profile;

  /// Typed values not saved yet, by detail key (a key present means edited, even to empty).
  final Map<String, Object?> _values = {};
  final Map<String, bool> _approvals = {};
  final Map<String, String> _errors = {};
  final Map<String, GlobalKey> _keys = {};
  bool _busy = false;

  /// Bumped on Save and Discard so the inputs start again from what is saved.
  int _round = 0;

  @override
  void initState() {
    super.initState();
    Nav.profileField.addListener(_reveal);
  }

  @override
  void dispose() {
    Nav.profileField.removeListener(_reveal);
    super.dispose();
  }

  void _reveal() {
    final key = Nav.profileField.value;
    if (key == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final c = _keys[key]?.currentContext;
      if (c != null && c.mounted) {
        Scrollable.ensureVisible(
          c,
          alignment: 0.15,
          duration: const Duration(milliseconds: 300),
        );
      }
      Nav.profileField.value = null;
    });
  }

  List<(FieldDescription, Future<void> Function())> _pending(
    ProfileData data,
  ) => [
    for (final f in data.allFields)
      if (saveOp(
            f,
            data.values[f.key],
            edited: _values.containsKey(f.key),
            value: _values[f.key],
            approved: _approvals[f.key],
          )
          case final op?)
        (f, op),
  ];

  void _discard() => setState(() {
    _values.clear();
    _approvals.clear();
    _errors.clear();
    _round++;
  });

  Future<void> _save(ProfileData data) async {
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _busy = true;
      _errors.clear();
    });
    final failed = <String, String>{};
    for (final (f, op) in _pending(data)) {
      try {
        await op();
      } on ApiError catch (e) {
        failed[f.key] = e.message;
      }
    }
    await Store.instance.refreshProfile();
    if (!mounted) return;
    setState(() {
      _busy = false;
      _values.removeWhere((k, _) => !failed.containsKey(k));
      _approvals.removeWhere((k, _) => !failed.containsKey(k));
      _errors.addAll(failed);
      if (failed.isEmpty) _round++;
    });
    if (failed.isEmpty) {
      Haptics.press();
      Toast.show('Saved');
    } else {
      Toast.show("Some details weren't saved.", error: true);
    }
  }

  Future<void> _remove(FieldDescription f) async {
    final ok = await confirmAction(
      context,
      title: 'Remove ${f.label}?',
      body: 'This detail and what you saved in it are removed.',
      action: 'Remove',
    );
    if (!ok) return;
    try {
      await Api.instance.del('/me/fields/${Api.enc(f.key)}');
      _values.remove(f.key);
      _approvals.remove(f.key);
      await Store.instance.refreshProfile();
      Toast.show('${f.label} removed');
    } on ApiError catch (e) {
      Toast.show(e.message, error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Store.instance,
      builder: (context, _) {
        final data = Store.instance.profile;
        final dirty = data != null && _pending(data).isNotEmpty;
        return AppPage(
          title: 'Your profile',
          subtitle: 'What your agents may share',
          controller: scroll,
          onRefresh: Store.instance.refreshProfile,
          bottomBar: !dirty
              ? null
              : Row(
                  children: [
                    Button(
                      'Discard',
                      kind: ButtonKind.ghost,
                      onTap: _busy ? null : _discard,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Button(
                        _busy ? 'Saving…' : 'Save',
                        kind: ButtonKind.success,
                        expand: true,
                        busy: _busy,
                        onTap: () => _save(data),
                      ),
                    ),
                  ],
                ),
          slivers: data == null
              ? [
                  Box(
                    Store.instance.offline
                        ? Notice(
                            title: "Couldn't load your profile.",
                            body: 'Check your connection and try again.',
                            action: 'Try again',
                            onAction: Store.instance.refreshProfile,
                          )
                        : const Column(
                            children: [Skeleton(rows: 5), Skeleton(rows: 3)],
                          ),
                  ),
                ]
              : _sections(context, data),
        );
      },
    );
  }

  Widget _field(
    ProfileData data,
    FieldDescription f, {
    String? note,
    bool removable = false,
  }) {
    return _DetailField(
      key: _keys.putIfAbsent(f.key, GlobalKey.new),
      round: _round,
      field: f,
      entry: data.values[f.key],
      note: note,
      email: f.key == 'email' ? data.emailVerification : null,
      value: _values.containsKey(f.key)
          ? _values[f.key]
          : data.values[f.key]?.value,
      approved: _approvals[f.key] ?? data.values[f.key]?.approved ?? false,
      error: _errors[f.key],
      onChanged: (v) => setState(() {
        _values[f.key] = v;
        _errors.remove(f.key);
      }),
      onApproved: (v) => setState(() => _approvals[f.key] = v),
      onRemove: removable ? () => _remove(f) : null,
    );
  }

  List<Widget> _sections(BuildContext context, ProfileData data) {
    final suggestions = data.suggestions;
    return [
      if (data.requests.isNotEmpty || suggestions.isNotEmpty)
        Box(
          CardGroup(
            title: 'Needs your attention',
            border: GT.warn,
            children: [
              for (final s in suggestions)
                RowTile(
                  leading: Icon(Icons.smart_toy_outlined, color: GT.brand),
                  title:
                      'Your agent suggested a value for ${data.labelFor(s.key)}',
                  subtitle: 'Check it, switch on Approved and save.',
                  onTap: () => Nav.profileField.value = s.key,
                ),
              for (final r in data.requests) _RequestRow(request: r),
            ],
          ),
        ),
      Box(
        CardGroup(
          title: 'Your data',
          children: [for (final f in data.standard) _field(data, f)],
        ),
      ),
      if (data.siteDetails.isNotEmpty)
        Box(
          CardGroup(
            title: 'Requested by sites',
            children: [
              for (final f in data.siteDetails)
                _field(
                  data,
                  f,
                  note:
                      '${f.site?.name ?? ''}${f.required ? ' · required' : ''}',
                ),
            ],
          ),
        ),
      Box(
        CardGroup(
          title: 'Your own data',
          note: "For you; sites don't receive these.",
          children: [
            for (final f in data.custom) _field(data, f, removable: true),
            RowTile(
              leading: Icon(Icons.add_circle_outline_rounded, color: GT.brand),
              title: 'Add a detail',
              titleColor: GT.brand,
              onTap: () => Nav.open(context, const AddDetailScreen()),
            ),
          ],
        ),
      ),
      Box(
        CardGroup(
          children: [
            SwitchRow(
              title: 'Let my agent fill in missing details without asking',
              subtitle: 'Off: its answers wait here for you to confirm.',
              value: data.agentAutoFill,
              onChanged: (v) async {
                try {
                  await Api.instance.put('/me/settings', {'agentAutoFill': v});
                  await Store.instance.refreshProfile();
                } on ApiError catch (e) {
                  Toast.show(e.message, error: true);
                }
              },
            ),
          ],
        ),
      ),
    ];
  }
}

/// One detail in the form: its name, the input for its type, and the Approved switch at the end.
class _DetailField extends StatelessWidget {
  const _DetailField({
    super.key,
    required this.round,
    required this.field,
    required this.entry,
    required this.value,
    required this.approved,
    required this.onChanged,
    required this.onApproved,
    this.note,
    this.email,
    this.error,
    this.onRemove,
  });
  final int round;
  final FieldDescription field;
  final Entry? entry;
  final Object? value;
  final bool approved;
  final ValueChanged<Object?> onChanged;
  final ValueChanged<bool> onApproved;
  final String? note;
  final EmailVerification? email;
  final String? error;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    final f = field;
    final e = entry;
    final isFile = f.type == 'file';
    // Nothing to approve until there is something saved or typed.
    final canApprove = isFile ? e != null : !isEmptyValue(value);
    final notes = [
      if (note != null && note!.isNotEmpty) note!,
      if (e?.suggested ?? false) 'Suggested by your agent',
      if (e != null && e.source == 'agent' && !e.suggested) 'from your agent',
    ];
    final toggle = Semantics(
      label: '${f.label} approved for sharing',
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Switch.adaptive(
            value: approved && canApprove,
            activeTrackColor: GT.success,
            onChanged: canApprove ? onApproved : null,
          ),
          SizedBox(
            width: 64,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                approved && canApprove ? 'Approved' : 'Not approved',
                style: T
                    .secondary(
                      color: approved && canApprove ? GT.success : GT.ink3,
                    )
                    .copyWith(fontSize: 11),
              ),
            ),
          ),
        ],
      ),
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  f.label,
                  style: T.secondary(weight: FontWeight.w600, color: GT.ink),
                ),
              ),
              if (email != null && e != null)
                StatusChip(
                  email!.verified ? 'Verified' : 'Not verified',
                  tone: email!.verified ? Tone.success : Tone.warn,
                ),
              if (onRemove != null)
                IconButton(
                  visualDensity: VisualDensity.compact,
                  tooltip: 'Remove ${f.label}',
                  icon: Icon(
                    Icons.delete_outline_rounded,
                    size: 20,
                    color: GT.danger,
                  ),
                  onPressed: onRemove,
                ),
            ],
          ),
          if (notes.isNotEmpty)
            Text(
              notes.join(' · '),
              style: T.secondary(color: GT.ink3).copyWith(fontSize: 12.5),
            ),
          const SizedBox(height: 8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: isFile
                    ? FileCell(
                        field: f,
                        value: e?.value is Map
                            ? Map<String, dynamic>.from(e!.value as Map)
                            : null,
                      )
                    : ValueInput(
                        key: ValueKey('${f.key}:$round'),
                        field: f,
                        value: value,
                        onChanged: onChanged,
                      ),
              ),
              const SizedBox(width: 8),
              toggle,
            ],
          ),
          if (error != null) ...[
            const SizedBox(height: 6),
            Text(error!, style: T.secondary(color: GT.danger)),
          ],
          if (email != null && e != null && !email!.verified) ...[
            const SizedBox(height: 10),
            EmailVerifier(status: email!),
          ],
        ],
      ),
    );
  }
}

/// "{site} asks for your {detail}", with the website's actions.
class _RequestRow extends StatefulWidget {
  const _RequestRow({required this.request});
  final RequestNotice request;
  @override
  State<_RequestRow> createState() => _RequestRowState();
}

class _RequestRowState extends State<_RequestRow> {
  bool _busy = false;

  Future<void> _act(String path, [Object? body]) async {
    setState(() => _busy = true);
    try {
      await Api.instance.post(path, body);
      await Store.instance.refreshProfile();
    } on ApiError catch (e) {
      Toast.show(e.message, error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final r = widget.request;
    final explain = switch (r.action) {
      'share' => "You've filled this in, but your permission doesn't include it. Share it with this site?",
      'approve' => "You've filled this in but marked it Not approved, so no site gets it. Approve it to share it with sites that ask?",
      _ => 'Fill it in and set it to Approved to share it with this site.',
    };
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  '${r.site.name} asks for your ${r.label}',
                  style: T.rowTitle(),
                ),
              ),
              if (r.required) ...[
                const SizedBox(width: 8),
                const StatusChip('required', tone: Tone.warn),
              ],
            ],
          ),
          const SizedBox(height: 4),
          Text(explain, style: T.secondary()),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (r.action == 'approve')
                Button(
                  'Approve',
                  small: true,
                  busy: _busy,
                  onTap: () => _act(
                    '/me/profile/values/${Api.enc(r.key)}/approval',
                    {'approved': true},
                  ),
                ),
              if (r.action == 'share')
                Button(
                  'Share with ${r.site.name}',
                  small: true,
                  busy: _busy,
                  onTap: () => _act('/me/requests/${r.id}/share'),
                ),
              if (r.action == 'fill')
                Button(
                  'Fill it in',
                  small: true,
                  onTap: () => Nav.profileField.value = r.key,
                ),
              Button(
                'Dismiss',
                small: true,
                kind: ButtonKind.ghost,
                onTap: _busy
                    ? null
                    : () => _act('/me/requests/${r.id}/dismiss'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
