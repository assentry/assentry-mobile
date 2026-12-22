import 'package:flutter/material.dart';

import '../core/haptics.dart';
import '../core/theme.dart';
import '../data/api.dart';
import '../data/auth.dart';
import 'toast.dart';
import 'widgets.dart';

/// Deletes the account, after the person types their password.
Future<void> deleteAccount(BuildContext context) async {
  final deleted = await showDialog<bool>(
    context: context,
    builder: (_) => const _DeleteAccount(),
  );
  if (deleted == true) Toast.show('Your account has been deleted');
}

class _DeleteAccount extends StatefulWidget {
  const _DeleteAccount();
  @override
  State<_DeleteAccount> createState() => _DeleteAccountState();
}

class _DeleteAccountState extends State<_DeleteAccount> {
  final _password = TextEditingController();
  bool _busy = false;
  String? _error;

  Future<void> _delete() async {
    if (_password.text.isEmpty) {
      setState(() => _error = 'Enter your password.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final nav = Navigator.of(context);
      await Auth.instance.deleteAccount(_password.text);
      Haptics.press();
      nav.pop(true);
    } on ApiError catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    backgroundColor: GT.dark ? const Color(0xFF141414) : GT.card,
    surfaceTintColor: Colors.transparent,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(GT.radius),
    ),
    title: Text('Delete your account?', style: T.title()),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'This deletes your account and everything in it: your details and files, your agents and their permissions, and your activity. Your agents are disconnected at once. This can\'t be undone.',
          style: T.body(color: GT.ink2),
        ),
        const SizedBox(height: 16),
        Field(
          label: 'Password',
          controller: _password,
          obscure: true,
          autofill: const [AutofillHints.password],
          error: _error,
          onSubmitted: (_) => _delete(),
        ),
      ],
    ),
    actions: [
      TextButton(
        onPressed: _busy ? null : () => Navigator.of(context).pop(false),
        child: Text('Cancel', style: T.body(weight: FontWeight.w600)),
      ),
      TextButton(
        onPressed: _busy ? null : _delete,
        child: Text(
          _busy ? 'Deleting…' : 'Delete account',
          style: T.body(weight: FontWeight.w700, color: GT.danger),
        ),
      ),
    ],
  );
}
