import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/haptics.dart';
import '../../core/theme.dart';
import '../../data/api.dart';
import '../../data/models.dart';
import '../../data/store.dart';
import '../../ui/format.dart';
import '../../ui/sheets.dart';
import '../../ui/template/app_page.dart';
import '../../ui/toast.dart';
import '../../ui/widgets.dart';
import 'value_input.dart';

/// One detail, with the right input for its type and the Approved / Not approved switch.
/// Saving does what the website's "Save your data" does for this row.
class DetailScreen extends StatefulWidget {
  const DetailScreen({
    super.key,
    required this.fieldKey,
    this.site,
    this.required = false,
    this.removable = false,
  });
  final String fieldKey;
  final SiteRef? site;
  final bool required;
  final bool removable;
  @override
  State<DetailScreen> createState() => _DetailScreenState();
}

class _DetailScreenState extends State<DetailScreen> {
  Object? _value;
  bool _valueEdited = false;
  bool? _approved;
  bool _busy = false;
  String? _error;

  ProfileData? get _data => Store.instance.profile;
  FieldDescription? get _field =>
      _data?.allFields.where((f) => f.key == widget.fieldKey).firstOrNull;
  Entry? get _entry => _data?.values[widget.fieldKey];

  Object? get _currentValue => _valueEdited ? _value : _entry?.value;
  bool get _savedApproved => _entry?.approved ?? false;
  bool get _currentApproved => _approved ?? _savedApproved;

  static bool _same(Object? a, Object? b) =>
      jsonEncode(isEmptyValue(a) ? null : a) ==
      jsonEncode(isEmptyValue(b) ? null : b);

  /// What Save would do, or null when nothing changed.
  Future<void> Function()? get _op {
    final f = _field;
    if (f == null) return null;
    final key = Api.enc(f.key);
    final entry = _entry;
    final approved = _currentApproved;
    if (f.type == 'file') {
      return entry != null && approved != _savedApproved
          ? () => Api.instance.post('/me/profile/values/$key/approval', {
              'approved': approved,
            })
          : null;
    }
    final value = _currentValue;
    final changed = !_same(value, entry?.value);
    if (changed && isEmptyValue(value)) {
      return entry == null
          ? null
          : () => Api.instance.del('/me/profile/values/$key');
    }
    if (changed) {
      return () => Api.instance.put('/me/profile/values/$key', {
        'value': value,
        'approved': approved,
      });
    }
    if (entry != null && approved != _savedApproved) {
      return () => Api.instance.post('/me/profile/values/$key/approval', {
        'approved': approved,
      });
    }
    return null;
  }

  void _reset() => setState(() {
    _value = null;
    _valueEdited = false;
    _approved = null;
    _error = null;
  });

  Future<void> _save() async {
    final op = _op;
    if (op == null) return;
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await op();
      await Store.instance.refreshProfile();
      _reset();
      Haptics.press();
      Toast.show('Saved');
    } on ApiError catch (e) {
      setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _removeDetail() async {
    final f = _field!;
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
      if (mounted) Navigator.of(context).pop();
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
        final f = _field;
        if (f == null) {
          return const AppPage(
            title: 'Detail',
            subtitle: 'Not found',
            slivers: [
              Box(
                Notice(
                  title: 'This detail is no longer here.',
                  body: 'It may have been removed.',
                ),
              ),
            ],
          );
        }
        final entry = _entry;
        final dirty = _op != null;
        final email = f.key == 'email' ? _data?.emailVerification : null;
        return PopScope(
          canPop: !dirty,
          onPopInvokedWithResult: (didPop, _) async {
            if (didPop) return;
            final leave = await confirmAction(
              context,
              title: 'Discard changes?',
              body: "You haven't saved this detail.",
              action: 'Discard',
            );
            if (leave && context.mounted) {
              _reset();
              Navigator.of(context).pop();
            }
          },
          child: AppPage(
            title: f.label,
            subtitle: widget.site != null
                ? '${widget.site!.name}${widget.required ? ' · required' : ''}'
                : (typeLabels[f.type] ?? 'Detail'),
            showMenu: false,
            bottomBar: f.type == 'file' && entry == null
                ? null
                : Row(
                    children: [
                      if (dirty) ...[
                        Button(
                          'Discard',
                          kind: ButtonKind.ghost,
                          onTap: _busy ? null : _reset,
                        ),
                        const SizedBox(width: 8),
                      ],
                      Expanded(
                        child: Button(
                          _busy ? 'Saving…' : 'Save',
                          kind: ButtonKind.success,
                          expand: true,
                          busy: _busy,
                          onTap: dirty ? _save : null,
                        ),
                      ),
                    ],
                  ),
            slivers: [
              if (entry?.suggested ?? false)
                Box(
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                      GT.margin,
                      16,
                      GT.margin,
                      0,
                    ),
                    child: CardBox(
                      border: GT.warn,
                      child: Row(
                        children: [
                          Icon(Icons.smart_toy_outlined, color: GT.brand),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'Suggested by your agent. Check it, set it to Approved and save.',
                              style: T.body(weight: FontWeight.w500),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              Box(
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    GT.margin,
                    GT.gap,
                    GT.margin,
                    0,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(left: 6, bottom: 8),
                        child: Text('YOUR DATA', style: T.label()),
                      ),
                      if (f.type == 'file')
                        _FileCell(
                          field: f,
                          value: entry?.value is Map
                              ? Map<String, dynamic>.from(entry!.value as Map)
                              : null,
                        )
                      else
                        ValueInput(
                          field: f,
                          value: _currentValue,
                          onChanged: (v) => setState(() {
                            _value = v;
                            _valueEdited = true;
                            _error = null;
                          }),
                        ),
                      if (f.type != 'file' && !isEmptyValue(_currentValue))
                        Align(
                          alignment: Alignment.centerLeft,
                          child: TextButton.icon(
                            onPressed: () => setState(() {
                              _value = null;
                              _valueEdited = true;
                            }),
                            icon: Icon(
                              Icons.delete_outline_rounded,
                              size: 18,
                              color: GT.danger,
                            ),
                            label: Text(
                              'Delete',
                              style: T.body(
                                color: GT.danger,
                                weight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                      if (_error != null) ...[
                        const SizedBox(height: 8),
                        Text(_error!, style: T.secondary(color: GT.danger)),
                      ],
                    ],
                  ),
                ),
              ),
              Box(
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    GT.margin,
                    GT.gap,
                    GT.margin,
                    0,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(left: 6, bottom: 8),
                        child: Text('SHARING', style: T.label()),
                      ),
                      Segmented<bool>(
                        options: const [
                          (false, 'Not approved', null),
                          (true, 'Approved', null),
                        ],
                        value: _currentApproved,
                        onChanged: (v) => setState(() => _approved = v),
                      ),
                      Hint(
                        _currentApproved
                            ? 'Sites you allow may receive it, and only if they asked for it.'
                            : 'Kept here. No site receives it.',
                        padding: const EdgeInsets.fromLTRB(6, 8, 6, 0),
                      ),
                    ],
                  ),
                ),
              ),
              if (email != null && entry != null)
                Box(
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                      GT.margin,
                      GT.gap,
                      GT.margin,
                      0,
                    ),
                    child: _EmailVerifier(status: email),
                  ),
                ),
              if (widget.removable)
                Box(
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                      GT.margin,
                      40,
                      GT.margin,
                      0,
                    ),
                    child: Button(
                      'Remove this detail',
                      kind: ButtonKind.danger,
                      expand: true,
                      onTap: _removeDetail,
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

/// Files upload straight away (they can't wait for Save), as on the website.
class _FileCell extends StatefulWidget {
  const _FileCell({required this.field, required this.value});
  final FieldDescription field;
  final Map<String, dynamic>? value;
  @override
  State<_FileCell> createState() => _FileCellState();
}

class _FileCellState extends State<_FileCell> {
  bool _busy = false;
  String? _status;
  bool _ok = true;

  Future<void> _run(Future<void> Function() fn, String done) async {
    setState(() {
      _busy = true;
      _status = null;
    });
    try {
      await fn();
      _ok = true;
      _status = done;
      await Store.instance.refreshProfile();
    } on ApiError catch (e) {
      _ok = false;
      _status = e.message;
    } catch (_) {
      _ok = false;
      _status = "Couldn't save.";
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _upload() async {
    final rules = widget.field.file;
    final exts = <String>{
      for (final t in rules?.contentTypes ?? const <String>[])
        ...switch (t) {
          'image/jpeg' => ['jpg', 'jpeg'],
          'image/png' => ['png'],
          'image/webp' => ['webp'],
          'application/pdf' => ['pdf'],
          'application/msword' => ['doc'],
          'application/vnd.openxmlformats-officedocument.wordprocessingml.document' =>
            ['docx'],
          'text/plain' => ['txt'],
          _ => <String>[],
        },
    }.toList();
    final picked = await FilePicker.pickFiles(
      type: exts.isEmpty ? FileType.any : FileType.custom,
      allowedExtensions: exts.isEmpty ? null : exts,
    );
    final file = picked.firstOrNull;
    if (file == null) return;
    final type = _contentType(file.name);
    await _run(() async {
      final bytes = await file.readAsBytes();
      final start = await Api.instance.post('/me/files', {
        'fieldKey': widget.field.key,
        'filename': file.name,
        'contentType': type,
        'size': bytes.length,
      });
      await Api.instance.upload(
        Map<String, dynamic>.from(start['upload'] as Map),
        bytes,
      );
      await Api.instance.post('/me/files/${start['fileId']}/complete');
    }, 'Uploaded.');
  }

  static String _contentType(String name) {
    final ext = name.split('.').last.toLowerCase();
    return const {
          'jpg': 'image/jpeg',
          'jpeg': 'image/jpeg',
          'png': 'image/png',
          'webp': 'image/webp',
          'pdf': 'application/pdf',
          'doc': 'application/msword',
          'docx': 'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
          'txt': 'text/plain',
        }[ext] ??
        'application/octet-stream';
  }

  /// "Download": saves a copy and opens the share sheet, where Save to Files and other apps are.
  Future<void> _download(BuildContext context) async {
    final v = widget.value!;
    try {
      final bytes = await Api.instance.bytes('/me/files/${v['fileId']}');
      final dir = await getTemporaryDirectory();
      final file = File('${dir.path}/${v['filename']}');
      await file.writeAsBytes(bytes);
      if (!context.mounted) return;
      final box = context.findRenderObject() as RenderBox?;
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(file.path, mimeType: '${v['contentType']}')],
          sharePositionOrigin: box == null
              ? null
              : box.localToGlobal(Offset.zero) & box.size,
        ),
      );
    } on ApiError catch (e) {
      Toast.show(e.message, error: true);
    } on PlatformException {
      Toast.show("Couldn't open it.", error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final v = widget.value;
    final rules = widget.field.file;
    return CardBox(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (v != null) ...[
            Row(
              children: [
                Icon(Icons.insert_drive_file_outlined, color: GT.brand),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('${v['filename']}', style: T.rowTitle()),
                      Text(
                        formatSize((v['size'] as num?)?.toInt() ?? 0),
                        style: T.secondary(),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                Builder(
                  builder: (c) => Button(
                    'Download',
                    small: true,
                    kind: ButtonKind.secondary,
                    icon: Icons.download_rounded,
                    onTap: () => _download(c),
                  ),
                ),
                Button(
                  'Remove',
                  small: true,
                  kind: ButtonKind.danger,
                  icon: Icons.delete_outline_rounded,
                  onTap: _busy
                      ? null
                      : () async {
                          final ok = await confirmAction(
                            context,
                            title: 'Remove this file?',
                            body: '${v['filename']} is deleted.',
                            action: 'Remove',
                          );
                          if (ok) {
                            await _run(
                              () => Api.instance.del(
                                '/me/profile/values/${Api.enc(widget.field.key)}',
                              ),
                              'Removed.',
                            );
                          }
                        },
                ),
              ],
            ),
            const SizedBox(height: 12),
          ] else ...[
            Text('No file yet', style: T.body(color: GT.ink2)),
            const SizedBox(height: 12),
          ],
          Button(
            _busy ? 'Uploading…' : (v != null ? 'Replace' : 'Upload'),
            icon: Icons.upload_file_rounded,
            busy: _busy,
            expand: true,
            onTap: _upload,
          ),
          const SizedBox(height: 8),
          Text(
            '${(rules?.contentTypes ?? const []).map(shortType).join(', ')} · up to ${formatSize(rules?.maxBytes ?? 10 * 1024 * 1024)}',
            style: T.secondary(color: GT.ink3),
          ),
          if (_status != null) ...[
            const SizedBox(height: 8),
            Text(
              _status!,
              style: T.secondary(color: _ok ? GT.ink2 : GT.danger),
            ),
          ],
        ],
      ),
    );
  }
}

const _verifyErrors = {
  'wrong_code': "That code isn't right. Check the email and try again.",
  'code_expired': 'That code has expired. Send a new one.',
  'too_many_attempts': 'Too many wrong tries. Send a new code.',
  'too_many_requests': 'Too many codes sent. Try again in an hour.',
  'email_changed':
      'Your email changed since that code was sent. Send a new one.',
  'no_pending_code': 'Send a code first.',
};

/// Proving the email shared with sites is the person's own: sites never receive it until then.
class _EmailVerifier extends StatefulWidget {
  const _EmailVerifier({required this.status});
  final EmailVerification status;
  @override
  State<_EmailVerifier> createState() => _EmailVerifierState();
}

class _EmailVerifierState extends State<_EmailVerifier> {
  bool _sent = false;
  bool _busy = false;
  final _code = TextEditingController();
  String? _message;
  bool _ok = true;

  @override
  void didUpdateWidget(_EmailVerifier old) {
    super.didUpdateWidget(old);
    if (old.status.email != widget.status.email) {
      _sent = false;
      _code.clear();
      _message = null;
    }
  }

  Future<void> _run(Future<void> Function() fn, [String? done]) async {
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      await fn();
      if (done != null) {
        _ok = true;
        _message = done;
      }
    } on ApiError catch (e) {
      _ok = false;
      _message = _verifyErrors[e.message] ?? 'Something went wrong. Try again.';
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.status.verified) {
      return const Align(
        alignment: Alignment.centerLeft,
        child: StatusChip('Verified', tone: Tone.success),
      );
    }
    return CardBox(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const StatusChip('Not verified', tone: Tone.warn),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  "Sites won't receive this email until you confirm it's yours.",
                  style: T.secondary(),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Button(
            _sent ? 'Send a new code' : 'Send code',
            small: true,
            kind: _sent ? ButtonKind.secondary : ButtonKind.primary,
            onTap: _busy
                ? null
                : () => _run(() async {
                    await Api.instance.post('/me/email-verification/start');
                    setState(() => _sent = true);
                  }, 'We sent a 6-digit code to ${widget.status.email}.'),
          ),
          if (_sent) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: Field(
                    controller: _code,
                    hint: '123456',
                    keyboard: TextInputType.number,
                    autofill: const [AutofillHints.oneTimeCode],
                    formatters: [
                      FilteringTextInputFormatter.digitsOnly,
                      LengthLimitingTextInputFormatter(6),
                    ],
                    onChanged: (_) => setState(() {}),
                  ),
                ),
                const SizedBox(width: 8),
                Button(
                  'Verify',
                  small: true,
                  onTap: _busy || _code.text.length != 6
                      ? null
                      : () => _run(() async {
                          await Api.instance.post(
                            '/me/email-verification/confirm',
                            {'code': _code.text},
                          );
                          await Store.instance.refreshProfile();
                        }),
                ),
              ],
            ),
          ],
          if (_message != null) ...[
            const SizedBox(height: 8),
            Text(
              _message!,
              style: T.secondary(color: _ok ? GT.ink2 : GT.danger),
            ),
          ],
        ],
      ),
    );
  }
}
