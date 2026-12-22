import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/theme.dart';
import '../../data/api.dart';
import '../../data/models.dart';
import '../../data/store.dart';
import '../../ui/format.dart';
import '../../ui/sheets.dart';
import '../../ui/toast.dart';
import '../../ui/widgets.dart';
import 'value_input.dart';

bool _same(Object? a, Object? b) =>
    jsonEncode(isEmptyValue(a) ? null : a) ==
    jsonEncode(isEmptyValue(b) ? null : b);

/// What saving one detail does, as the website's "Save your data" does for its row,
/// or null when nothing changed. Files upload on their own, so only their approval is saved here.
Future<void> Function()? saveOp(
  FieldDescription f,
  Entry? entry, {
  required bool edited,
  Object? value,
  bool? approved,
}) {
  final key = Api.enc(f.key);
  final saved = entry?.approved ?? false;
  final on = approved ?? saved;
  if (f.type == 'file') {
    return entry != null && on != saved
        ? () => Api.instance.post('/me/profile/values/$key/approval', {
            'approved': on,
          })
        : null;
  }
  final v = edited ? value : entry?.value;
  final changed = !_same(v, entry?.value);
  if (changed && isEmptyValue(v)) {
    return entry == null
        ? null
        : () => Api.instance.del('/me/profile/values/$key');
  }
  if (changed) {
    return () => Api.instance.put('/me/profile/values/$key', {
      'value': v,
      'approved': on,
    });
  }
  if (entry != null && on != saved) {
    return () =>
        Api.instance.post('/me/profile/values/$key/approval', {'approved': on});
  }
  return null;
}

/// Files upload straight away (they can't wait for Save), as on the website.
class FileCell extends StatefulWidget {
  const FileCell({super.key, required this.field, required this.value});
  final FieldDescription field;
  final Map<String, dynamic>? value;
  @override
  State<FileCell> createState() => FileCellState();
}

class FileCellState extends State<FileCell> {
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
class EmailVerifier extends StatefulWidget {
  const EmailVerifier({super.key, required this.status});
  final EmailVerification status;
  @override
  State<EmailVerifier> createState() => EmailVerifierState();
}

class EmailVerifierState extends State<EmailVerifier> {
  bool _sent = false;
  bool _busy = false;
  final _code = TextEditingController();
  String? _message;
  bool _ok = true;

  @override
  void didUpdateWidget(EmailVerifier oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.status.email != widget.status.email) {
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
