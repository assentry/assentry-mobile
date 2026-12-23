import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/haptics.dart';
import '../../core/theme.dart';
import '../../data/api.dart';
import '../../data/models.dart';
import '../../data/store.dart';
import '../../ui/sheets.dart';
import '../../ui/toast.dart';
import '../../ui/widgets.dart';
import '../profile/value_input.dart' show PickerBox;

/// Revoke one permission, after asking; used wherever a permission is shown.
Future<void> revokePermission(BuildContext context, Grant g) async {
  final ok = await confirmAction(
    context,
    title: 'Revoke this permission?',
    body: 'The agent can no longer use it.',
    action: 'Revoke',
  );
  if (!ok) return;
  try {
    await Api.instance.post('/grants/${g.id}/revoke');
    await Store.instance.refreshDashboard();
    Toast.show('Permission revoked');
  } on ApiError catch (e) {
    Toast.show(e.message, error: true);
  }
}

/// Delete a revoked agent, after asking; true once it's gone. Used on the agent page and
/// the agents list.
Future<bool> deleteAgent(BuildContext context, Agent agent) async {
  final ok = await confirmAction(
    context,
    title: 'Delete this agent?',
    body:
        'It and its past permissions are removed. Your activity history stays.',
    action: 'Delete',
  );
  if (!ok) return false;
  try {
    await Api.instance.del('/agents/${agent.id}');
    await Store.instance.refreshDashboard();
    Toast.show('${agent.name} deleted');
    return true;
  } on ApiError catch (e) {
    Toast.show(e.message, error: true);
    return false;
  }
}

/// The agent's one permission, from the agents list: set it up, or update it (the
/// details it may share and how long, from now). Updating an expired or revoked one
/// brings it back. Saving closes the sheet.
abstract final class PermissionSheet {
  static Future<void> show(
    BuildContext context,
    Agent agent, {
    Grant? existing,
  }) => showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: GT.dark ? const Color(0xFF111111) : GT.page,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(GT.sheet)),
    ),
    builder: (c) => Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(c).bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(0, 20, 0, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: GT.margin),
              child: Text(
                existing == null
                    ? 'Set up permission'
                    : (existing.active
                          ? 'Update permission'
                          : 'Renew permission'),
                style: T.title(),
              ),
            ),
            const SizedBox(height: 4),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: GT.margin),
              child: Text('For ${agent.name}', style: T.secondary()),
            ),
            _GrantForm(
              agent: agent,
              grants: const [],
              inSheet: true,
              existing: existing,
            ),
          ],
        ),
      ),
    ),
  );
}

class _GrantForm extends StatefulWidget {
  const _GrantForm({
    required this.agent,
    required this.grants,
    this.inSheet = false,
    this.existing,
  });
  final Agent agent;
  final List<Grant> grants;

  /// The permission being updated in place, if any (no new one is made).
  final Grant? existing;

  /// In the Add permission sheet: no section label, and granting closes the sheet.
  final bool inSheet;
  @override
  State<_GrantForm> createState() => _GrantFormState();
}

class _GrantFormState extends State<_GrantForm> {
  late List<String> _fields =
      widget.existing?.consentedFields.toList() ?? ['name', 'email'];
  final _minutes = TextEditingController(text: '60');
  bool _busy = false;
  bool _done = false;
  String? _error;

  bool get _alreadyGranted => widget.grants.any(
    (g) =>
        g.active &&
        g.consentedFields.length == _fields.length &&
        g.consentedFields.every(_fields.contains),
  );

  Future<void> _grant() async {
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _busy = true;
      _done = false;
      _error = null;
    });
    try {
      final minutes = int.tryParse(_minutes.text) ?? 60;
      final existing = widget.existing;
      if (existing != null) {
        await Api.instance.patch('/grants/${existing.id}', {
          'consentedFields': _fields,
          'expiresInMinutes': minutes,
        });
      } else {
        await Api.instance.post('/grants', {
          'agentId': widget.agent.id,
          'consentedFields': _fields,
          'expiresInMinutes': minutes,
        });
      }
      Haptics.press();
      _done = true;
      await Store.instance.refreshDashboard();
      if (widget.inSheet && mounted) {
        Navigator.of(context).pop();
        Toast.show(
          widget.existing == null
              ? 'Permission set up'
              : (widget.existing!.active
                    ? 'Permission updated'
                    : 'Permission renewed'),
        );
        return;
      }
      Toast.show(
        widget.existing == null ? 'Permission set up' : 'Permission updated',
      );
    } on ApiError catch (e) {
      _error = e.message;
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final standard =
        Store.instance.standardFields ?? const <FieldDescription>[];
    final already = _alreadyGranted;
    final chosen = _fields.map(Store.instance.labelOf).join(', ');
    return Padding(
      padding: const EdgeInsets.fromLTRB(GT.margin, GT.gap, GT.margin, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (!widget.inSheet)
            Padding(
              padding: const EdgeInsets.only(left: 6, bottom: 8),
              child: Text('GRANT PERMISSION', style: T.label()),
            ),
          CardBox(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  "Let this agent act for you, with only the details you choose, for a limited time. Participating sites check this with Assentry. It isn't a password, and there's nothing to copy.",
                  style: T.secondary(),
                ),
                const SizedBox(height: 16),
                Text(
                  'Details it may share',
                  style: T.secondary(weight: FontWeight.w600),
                ),
                const SizedBox(height: 6),
                PickerBox(
                  text: chosen.isEmpty ? 'Choose details' : chosen,
                  placeholder: chosen.isEmpty,
                  onTap: () async {
                    final picked = await pickMany<String>(
                      context,
                      title: 'Details it may share',
                      selected: _fields.toSet(),
                      options: [
                        for (final f in standard) PickOption(f.key, f.label),
                      ],
                    );
                    if (picked != null) {
                      // Keep the catalogue's order, as the website's list does.
                      setState(() {
                        _fields = [
                          for (final f in standard)
                            if (picked.contains(f.key)) f.key,
                        ];
                        _done = false;
                      });
                    }
                  },
                ),
                const SizedBox(height: 14),
                Field(
                  label: 'Expires in (minutes)',
                  controller: _minutes,
                  keyboard: TextInputType.number,
                  formatters: [FilteringTextInputFormatter.digitsOnly],
                ),
                const SizedBox(height: 16),
                Button(
                  widget.existing != null
                      ? (_busy
                            ? 'Saving…'
                            : (widget.existing!.active
                                  ? 'Update permission'
                                  : 'Renew permission'))
                      : already
                      ? '✓ Granted'
                      : (_busy ? 'Granting…' : 'Grant permission'),
                  expand: true,
                  busy: _busy,
                  onTap: (already && widget.existing == null) || _fields.isEmpty
                      ? null
                      : _grant,
                ),
                if (already && !_done && widget.existing == null) ...[
                  const SizedBox(height: 10),
                  Text(
                    'It already has an active permission for these details. Choose different details to grant another, or revoke it below.',
                    style: T.secondary(color: GT.ink3),
                  ),
                ],
                if (_error != null) ...[
                  const SizedBox(height: 10),
                  Text(_error!, style: T.secondary(color: GT.danger)),
                ],
                if (_done) ...[
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: GT.successBg,
                      borderRadius: BorderRadius.circular(GT.control),
                    ),
                    child: Text(
                      'Granted. Your agent can now sign in to participating sites for you. Each site only gets the details it asks for and you allowed here, and you can see and end every sign-in under Activity.',
                      style: T.secondary(color: GT.ink),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
