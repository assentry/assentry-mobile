import 'package:phone_numbers_parser/phone_numbers_parser.dart';
import 'package:intl/intl.dart';

import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../core/haptics.dart';
import '../../core/theme.dart';
import '../../data/api.dart';
import '../../data/models.dart';
import '../../data/store.dart';
import '../../data/countries.dart';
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
      onEdit: (on) => setState(() {
        if (on) {
          _editing = f.key;
        } else if (_editing == f.key) {
          _editing = null;
        }
      }),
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

/// One detail: its name, its value (or "Not set"), and the Approved switch at the end.
/// Tapping it puts the cursor right where the value is, with no box around it; it saves when you
/// tap away or press return. Dates, choices, countries and yes/no open their picker instead,
/// and files a small sheet.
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

const _typed = {
  'text',
  'long_text',
  'email',
  'url',
  'integer',
  'decimal',
  'phone',
  'address',
};
const _addressParts = [
  ('street_address', 'Street and number'),
  ('locality', 'Town or city'),
  ('region', 'County, state or region'),
  ('postal_code', 'Postcode'),
];

class _DetailRowState extends State<_DetailRow> {
  final _group = FocusNode();
  Map<String, TextEditingController> _c = {};
  String? _country;
  bool _picking = false;
  bool _saving = false;
  bool _switching = false;
  String? _error;

  FieldDescription get _f => widget.field;

  @override
  void initState() {
    super.initState();
    if (widget.editing) _begin();
  }

  @override
  void didUpdateWidget(_DetailRow old) {
    super.didUpdateWidget(old);
    if (!old.editing && widget.editing) _begin();
    if (old.editing && !widget.editing) _end();
  }

  @override
  void dispose() {
    _group.dispose();
    for (final c in _c.values) {
      c.dispose();
    }
    super.dispose();
  }

  void _begin() {
    _error = null;
    final v = widget.entry?.value;
    if (_f.type == 'address') {
      final a = v is Map
          ? Map<String, dynamic>.from(v)
          : const <String, dynamic>{};
      _c = {
        for (final (k, _) in _addressParts)
          k: TextEditingController(text: '${a[k] ?? ''}'),
      };
      _country = a['country'] as String?;
    } else {
      final text = isEmptyValue(v)
          ? ''
          : (_f.type == 'phone' ? describeValue(_f, v) : '$v');
      _c = {'v': TextEditingController(text: text)};
    }
  }

  void _end() {
    final old = _c;
    _c = {};
    WidgetsBinding.instance.addPostFrameCallback((_) {
      for (final c in old.values) {
        c.dispose();
      }
    });
  }

  Object? _typedValue() {
    if (_f.type == 'address') {
      final a = <String, dynamic>{
        for (final (k, _) in _addressParts)
          if (_c[k]!.text.trim().isNotEmpty) k: _c[k]!.text.trim(),
        'country': ?_country,
      };
      return a.isEmpty ? null : a;
    }
    final s = _c['v']!.text.trim();
    if (s.isEmpty) return null;
    switch (_f.type) {
      case 'integer':
        return int.tryParse(s) ?? s;
      case 'decimal':
        return num.tryParse(s) ?? s;
      case 'phone':
        try {
          if (s.startsWith('+')) return PhoneNumber.parse(s).international;
          final region = ui.PlatformDispatcher.instance.locale.countryCode;
          final home =
              IsoCode.values.where((c) => c.name == region).firstOrNull ??
              IsoCode.GB;
          return PhoneNumber.parse(s, destinationCountry: home).international;
        } catch (_) {
          return s;
        }
      default:
        return s;
    }
  }

  /// Saves a value as the website's "Save your data" does for this row.
  Future<void> _commit(Object? value) async {
    final op = saveOp(_f, widget.entry, edited: true, value: value);
    if (op == null) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await op();
      await Store.instance.refreshProfile();
      Haptics.select();
    } on ApiError catch (e) {
      if (mounted) setState(() => _error = e.message);
      Toast.show(e.message, error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _finish() async {
    if (!widget.editing || _c.isEmpty) return;
    final value = _typedValue();
    await _commit(value);
    if (mounted && _error == null) widget.onEdit(false);
  }

  Future<void> _pickAddressCountry() async {
    _picking = true;
    final picked = await pickOne<String>(
      context,
      title: 'Country',
      selected: _country ?? '',
      options: [
        const PickOption('', 'Not set'),
        for (final (code, name) in countries)
          PickOption(code, name, leading: flag(code)),
      ],
    );
    _picking = false;
    if (!mounted) return;
    if (picked != null) {
      setState(() => _country = picked.isEmpty ? null : picked);
    }
    await _finish();
  }

  /// Rows without typing: open the picker, save the choice.
  Future<void> _pick() async {
    final f = _f;
    final v = widget.entry?.value;
    switch (f.type) {
      case 'file':
        await fileActions(
          context,
          f,
          v is Map ? Map<String, dynamic>.from(v) : null,
        );
      case 'date':
        final d = DateTime.tryParse('${v ?? ''}');
        final picked = await showDatePicker(
          context: context,
          initialDate: d ?? DateTime(1990),
          firstDate: DateTime(1900),
          lastDate: DateTime(2100),
        );
        if (picked != null) {
          await _commit(DateFormat('yyyy-MM-dd').format(picked));
        }
      case 'boolean':
        final picked = await pickOne<String>(
          context,
          title: f.label,
          selected: v == true ? 'yes' : (v == false ? 'no' : ''),
          options: const [
            PickOption('yes', 'Yes'),
            PickOption('no', 'No'),
            PickOption('', 'Not set'),
          ],
        );
        if (picked != null) {
          await _commit(picked == '' ? null : picked == 'yes');
        }
      case 'country':
      case 'choice':
        final picked = await pickOne<String>(
          context,
          title: f.label,
          selected: '${v ?? ''}',
          options: [
            const PickOption('', 'Not set'),
            if (f.type == 'country')
              for (final (code, name) in countries)
                PickOption(code, name, leading: flag(code))
            else
              for (final o in f.options) PickOption(o, o),
          ],
        );
        if (picked != null) await _commit(picked.isEmpty ? null : picked);
    }
  }

  /// The switch saves on its own: approving or un-approving what is already saved.
  Future<void> _approve(bool on) async {
    setState(() => _switching = true);
    try {
      await Api.instance.post(
        '/me/profile/values/${Api.enc(_f.key)}/approval',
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

  Widget _input(
    String key,
    String hint, {
    bool first = false,
    bool last = true,
  }) {
    final long = _f.type == 'long_text';
    return TextField(
      controller: _c[key],
      groupId: this,
      autofocus: first,
      style: T.secondary(color: GT.ink),
      cursorColor: GT.brand,
      maxLines: long ? null : 1,
      minLines: 1,
      textInputAction: long
          ? TextInputAction.newline
          : (last ? TextInputAction.done : TextInputAction.next),
      keyboardType: switch (_f.type) {
        'email' => TextInputType.emailAddress,
        'url' => TextInputType.url,
        'phone' => TextInputType.phone,
        'integer' => const TextInputType.numberWithOptions(signed: true),
        'decimal' => const TextInputType.numberWithOptions(
          signed: true,
          decimal: true,
        ),
        'long_text' => TextInputType.multiline,
        _ => TextInputType.text,
      },
      textCapitalization: switch (_f.type) {
        'text' || 'long_text' => TextCapitalization.sentences,
        'address' => TextCapitalization.words,
        _ => TextCapitalization.none,
      },
      autocorrect: _f.type == 'text' || _f.type == 'long_text',
      decoration: InputDecoration.collapsed(
        hintText: hint,
        hintStyle: T.secondary(color: GT.ink3),
      ),
      onTapOutside: (_) => _group.unfocus(),
      onSubmitted: last ? (_) => _group.unfocus() : null,
    );
  }

  Widget _editor() {
    if (_f.type != 'address') return _input('v', 'Not set', first: true);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final (i, (k, label)) in _addressParts.indexed) ...[
          _input(k, label, first: i == 0, last: false),
          const SizedBox(height: 6),
        ],
        TapRegion(
          groupId: this,
          child: Pressable(
            semantics: 'Country',
            onTap: _pickAddressCountry,
            child: Text(
              _country == null
                  ? 'Country'
                  : '${flag(_country!)} ${countryName(_country!)}',
              style: T.secondary(color: _country == null ? GT.ink3 : GT.ink),
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _verifyEmail(EmailVerification status) =>
      showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        backgroundColor: GT.page,
        builder: (c) => Padding(
          padding: EdgeInsets.fromLTRB(
            16,
            20,
            16,
            20 +
                MediaQuery.viewInsetsOf(c).bottom +
                MediaQuery.paddingOf(c).bottom,
          ),
          child: EmailVerifier(status: status),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final f = _f;
    final e = widget.entry;
    final declared = e != null && (f.type == 'file' || !isEmptyValue(e.value));
    final email = widget.email;
    final editing = widget.editing && _c.isNotEmpty;
    final notes = [
      if (widget.note != null && widget.note!.isNotEmpty) widget.note!,
      if (e?.suggested ?? false) 'Suggested by your agent',
      if (e != null && e.source == 'agent' && !e.suggested) 'from your agent',
      if (email != null && declared)
        email.verified ? 'Verified' : 'Not verified',
    ];
    final value = Text(
      declared ? describeValue(f, e.value) : 'Not set',
      style: T.secondary(color: declared ? GT.ink2 : GT.ink3),
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
    );
    final body = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(child: Text(f.label, style: T.rowTitle())),
            if (editing && widget.onRemove != null)
              TapRegion(
                groupId: this,
                child: Pressable(
                  semantics: 'Remove ${f.label}',
                  onTap: widget.onRemove!,
                  child: Padding(
                    padding: const EdgeInsets.only(left: 8),
                    child: Icon(
                      Icons.delete_outline_rounded,
                      size: 18,
                      color: GT.danger,
                    ),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 2),
        if (editing)
          Focus(
            focusNode: _group,
            onFocusChange: (has) {
              if (!has && !_picking) _finish();
            },
            child: _editor(),
          )
        else
          value,
        if (notes.isNotEmpty)
          Row(
            children: [
              Flexible(
                child: Text(
                  notes.join(' · '),
                  style: T.secondary(color: GT.ink3).copyWith(fontSize: 12.5),
                ),
              ),
              if (email != null && declared && !email.verified) ...[
                const SizedBox(width: 8),
                Pressable(
                  semantics: 'Verify your email',
                  onTap: () => _verifyEmail(email),
                  child: Text(
                    'Verify',
                    style: T
                        .secondary(color: GT.brand, weight: FontWeight.w600)
                        .copyWith(fontSize: 12.5),
                  ),
                ),
              ],
            ],
          ),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              _error!,
              style: T.secondary(color: GT.danger).copyWith(fontSize: 12.5),
            ),
          ),
      ],
    );
    return Pressable(
      semantics:
          '${f.label}, ${declared ? describeValue(f, e.value) : 'Not set'}',
      onTap: editing || _saving
          ? null
          : () => _typed.contains(f.type) ? widget.onEdit(true) : _pick(),
      onLongPress: widget.onRemove,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 10, 12),
        child: Row(
          children: [
            Expanded(child: body),
            const SizedBox(width: 8),
            if (_saving)
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 14),
                child: SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator.adaptive(strokeWidth: 2),
                ),
              )
            else
              Switch.adaptive(
                value: declared && e.approved,
                activeTrackColor: GT.success,
                onChanged: declared && !_switching ? _approve : null,
              ),
          ],
        ),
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
