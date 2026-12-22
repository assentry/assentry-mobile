import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/theme.dart';
import '../../data/api.dart';
import '../../data/auth.dart';
import '../../ui/brand.dart';
import '../../ui/menu_link.dart';
import '../../ui/texture.dart';
import '../../ui/widgets.dart';

/// Before signing in: the band colour full screen with the website's grid, and the logo.
class _AuthFrame extends StatelessWidget {
  const _AuthFrame({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light.copyWith(
        statusBarColor: Colors.transparent,
      ),
      child: Scaffold(
        backgroundColor: GT.band,
        body: GestureDetector(
          onTap: () => FocusManager.instance.primaryFocus?.unfocus(),
          behavior: HitTestBehavior.translucent,
          child: Stack(
            children: [
              const Positioned(
                left: 0,
                right: 0,
                top: 0,
                height: 420,
                child: GridTexture(),
              ),
              SafeArea(child: child),
            ],
          ),
        ),
      ),
    );
  }
}

enum AuthMode { login, signup }

/// The website's log in and sign up form, word for word.
class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key, required this.mode});
  final AuthMode mode;
  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  late AuthMode _mode = widget.mode;
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _show = false;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _error = Auth.instance.signedOutMessage;
  }

  Future<void> _submit() async {
    FocusManager.instance.primaryFocus?.unfocus();
    final email = _email.text.trim();
    final password = _password.text;
    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email)) {
      setState(() => _error = 'Enter your email address.');
      return;
    }
    if (password.length < 8) {
      setState(() => _error = 'Your password needs at least 8 characters.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      if (_mode == AuthMode.login) {
        await Auth.instance.logIn(email: email, password: password);
      } else {
        await Auth.instance.signUp(
          name: _name.text,
          email: email,
          password: password,
        );
      }
      // The app switches to the signed-in screens by itself.
      if (mounted) Navigator.of(context).popUntil((r) => r.isFirst);
    } on ApiError catch (e) {
      setState(() => _error = e.message);
    } catch (_) {
      setState(() => _error = 'Something went wrong');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final login = _mode == AuthMode.login;
    return _AuthFrame(
      child: LayoutBuilder(
        builder: (context, c) => SingleChildScrollView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: EdgeInsets.fromLTRB(
            16,
            24,
            16,
            24 + MediaQuery.viewInsetsOf(context).bottom,
          ),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: c.maxHeight - 48),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Wordmark(size: 38, color: GT.bandInk),
                const SizedBox(height: 32),
                CardBox(
                  padding: const EdgeInsets.all(20),
                  child: AutofillGroup(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          login ? 'Welcome back' : 'Create your account',
                          style: T.title(),
                        ),
                        const SizedBox(height: 20),
                        if (!login) ...[
                          Field(
                            label: 'Name',
                            controller: _name,
                            autofill: const [AutofillHints.name],
                            action: TextInputAction.next,
                            capitalization: TextCapitalization.words,
                          ),
                          const SizedBox(height: 14),
                        ],
                        Field(
                          label: 'Email',
                          controller: _email,
                          hint: 'you@example.com',
                          keyboard: TextInputType.emailAddress,
                          autofill: const [AutofillHints.email],
                          action: TextInputAction.next,
                        ),
                        const SizedBox(height: 14),
                        Field(
                          label: 'Password',
                          controller: _password,
                          hint: login ? null : 'At least 8 characters',
                          obscure: !_show,
                          autofill: [
                            login
                                ? AutofillHints.password
                                : AutofillHints.newPassword,
                          ],
                          action: TextInputAction.done,
                          onSubmitted: (_) => _submit(),
                          suffix: IconButton(
                            tooltip: _show ? 'Hide password' : 'Show password',
                            onPressed: () => setState(() => _show = !_show),
                            icon: Icon(
                              _show
                                  ? Icons.visibility_off_outlined
                                  : Icons.visibility_outlined,
                              color: GT.ink3,
                            ),
                          ),
                        ),
                        if (_error != null) ...[
                          const SizedBox(height: 12),
                          Text(_error!, style: T.secondary(color: GT.danger)),
                        ],
                        const SizedBox(height: 20),
                        Button(
                          _busy
                              ? 'Please wait…'
                              : (login ? 'Log in' : 'Create account'),
                          onTap: _submit,
                          busy: _busy,
                          expand: true,
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                // Swap between logging in and creating an account, quietly, under the form.
                Pressable(
                  semantics: login ? 'Create an account' : 'Log in',
                  onTap: () => setState(() {
                    _mode = login ? AuthMode.signup : AuthMode.login;
                    _error = null;
                  }),
                  child: Text.rich(
                    TextSpan(
                      text: login
                          ? 'New to Assentry? '
                          : 'Already have an account? ',
                      style: T.secondary(
                        color: GT.bandInk.withValues(alpha: 0.7),
                      ),
                      children: [
                        TextSpan(
                          text: login ? 'Create an account' : 'Log in',
                          style: T.secondary(
                            color: GT.bandInk,
                            weight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                const LegalLinks(onBand: true),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
