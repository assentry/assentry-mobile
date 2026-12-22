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

/// The website's profile. Each detail is a row with its value and an Approved switch at the end
/// (the switch saves at once). Tapping a row opens it for editing right there, keyboard up,
/// with Cancel and Save; files upload straight away.
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});
  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> with ScrollToTop {
  @override
  int get tabIndex => Nav.profile;

  final Map<String, GlobalKey> _keys = {};

  /// The detail being edited, if any: only one at a time.
  String? _editing;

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

  /// "Fill it in" and suggestions open the detail and bring it into view.
  void _reveal() {
    final key = Nav.profileField.value;
    if (key == null) return;
    setState(() => _editing = key);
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
      await Store.instance.refreshProfile();
      if (mounted) setState(() => _editing = null);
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
        return AppPage(
          title: 'Your profile',
          subtitle: 'What your agents may share',
          controller: scroll,
          onRefresh: Store.instance.refreshProfile,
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

  Widget _row(
    ProfileData data,
    FieldDescription f, {
    String? note,
    bool removable = false,
  }) {
    return _DetailRow(
      key: _keys.putIfAbsent(f.key, GlobalKey.new),
      field: f,
      entry: data.values[f.key],
      note: note,
      email: f.key == 'email' ? data.emailVerification : null,
      editing: _editing == f.key,
      onEdit: (on) => setState(() => _editing = on ? f.key : null),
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
                  subtitle: 'Check it, then switch on Approved.',
                  onTap: () => Nav.profileField.value = s.key,
                ),
              for (final r in data.requests) _RequestRow(request: r),
            ],
          ),
        ),
      Box(
        CardGroup(
          title: 'Your data',
          children: [for (final f in data.standard) _row(data, f)],
        ),
      ),
      if (data.siteDetails.isNotEmpty)
        Box(
          CardGroup(
            title: 'Requested by sites',
            children: [
              for (final f in data.siteDetails)
                _row(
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
            for (final f in data.custom) _row(data, f, removable: true),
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

/// One detail. Closed: its name, its value (or "Not set"), and the Approved switch.
/// Open: the input for its type, keyboard up, with Cancel and Save.
class _DetailRow extends StatefulWidget {
  const _DetailRow({
    super.key,
    required this.field,
    required this.entry,
    required this.editing,
    required this.onEdit,
    this.note,
    this.email,
    this.onRemove,
  });
  final FieldDescription field;
  final Entry? entry;
  final bool editing;
  final ValueChanged<bool> onEdit;
  final String? note;
  final EmailVerification? email;
  final VoidCallback? onRemove;
  @override
  State<_DetailRow> createState() => _DetailRowState();
}

class _DetailRowState extends State<_DetailRow> {
  Object? _draft;
  bool _edited = false;
  bool _busy = false;
  bool _switching = false;
  String? _error;

  @override
  void didUpdateWidget(_DetailRow old) {
    super.didUpdateWidget(old);
    if (old.editing && !widget.editing) _clear();
  }

  void _clear() {
    _draft = null;
    _edited = false;
    _error = null;
  }

  Future<void> _save() async {
    final op = saveOp(
      widget.field,
      widget.entry,
      edited: _edited,
      value: _draft,
    );
    if (op == null) {
      widget.onEdit(false);
      return;
    }
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await op();
      await Store.instance.refreshProfile();
      Haptics.press();
      widget.onEdit(false);
      Toast.show('Saved');
    } on ApiError catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// The switch saves on its own: approving or un-approving what is already saved.
  Future<void> _approve(bool on) async {
    setState(() => _switching = true);
    try {
      await Api.instance.post(
        '/me/profile/values/${Api.enc(widget.field.key)}/approval',
        {'approved': on},
      );
      await Store.instance.refreshProfile();
      Haptics.select();
    } on ApiError catch (e) {
      Toast.show(e.message, error: true);
    } finally {
      if (mounted) setState(() => _switching = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final f = widget.field;
    final e = widget.entry;
    final isFile = f.type == 'file';
    final declared = e != null && (isFile || !isEmptyValue(e.value));
    final email = widget.email;
    final notes = [
      if (widget.note != null && widget.note!.isNotEmpty) widget.note!,
      if (e?.suggested ?? false) 'Suggested by your agent',
      if (e != null && e.source == 'agent' && !e.suggested) 'from your agent',
      if (email != null && declared)
        email.verified ? 'Verified' : 'Not verified',
    ];
    final toggle = Switch.adaptive(
      value: declared && e.approved,
      activeTrackColor: GT.success,
      onChanged: declared && !_switching ? _approve : null,
    );

    if (!widget.editing) {
      return Pressable(
        semantics:
            '${f.label}, ${declared ? describeValue(f, e.value) : 'Not set'}, ${declared && e.approved ? 'approved' : 'not approved'}',
        onTap: () => widget.onEdit(true),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 10, 12),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(f.label, style: T.rowTitle()),
                    const SizedBox(height: 2),
                    Text(
                      declared ? describeValue(f, e.value) : 'Not set',
                      style: T.secondary(color: declared ? GT.ink2 : GT.ink3),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (notes.isNotEmpty)
                      Text(
                        notes.join(' · '),
                        style: T
                            .secondary(color: GT.ink3)
                            .copyWith(fontSize: 12.5),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              toggle,
            ],
          ),
        ),
      );
    }

    return Container(
      color: GT.brandTint.withValues(alpha: 0.35),
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text(f.label, style: T.rowTitle())),
              if (widget.onRemove != null)
                IconButton(
                  visualDensity: VisualDensity.compact,
                  tooltip: 'Remove ${f.label}',
                  icon: Icon(
                    Icons.delete_outline_rounded,
                    size: 20,
                    color: GT.danger,
                  ),
                  onPressed: widget.onRemove,
                ),
            ],
          ),
          const SizedBox(height: 8),
          if (isFile)
            FileCell(
              field: f,
              value: e?.value is Map
                  ? Map<String, dynamic>.from(e!.value as Map)
                  : null,
            )
          else
            ValueInput(
              field: f,
              value: _edited ? _draft : e?.value,
              autofocus: true,
              onChanged: (v) => setState(() {
                _draft = v;
                _edited = true;
                _error = null;
              }),
            ),
          if (_error != null) ...[
            const SizedBox(height: 6),
            Text(_error!, style: T.secondary(color: GT.danger)),
          ],
          if (email != null && declared && !email.verified) ...[
            const SizedBox(height: 10),
            EmailVerifier(status: email),
          ],
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              Button(
                isFile ? 'Done' : 'Cancel',
                small: true,
                kind: ButtonKind.ghost,
                onTap: _busy ? null : () => widget.onEdit(false),
              ),
              if (!isFile) ...[
                const SizedBox(width: 8),
                Button(
                  _busy ? 'Saving…' : 'Save',
                  small: true,
                  kind: ButtonKind.success,
                  busy: _busy,
                  onTap: _save,
                ),
              ],
            ],
          ),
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
