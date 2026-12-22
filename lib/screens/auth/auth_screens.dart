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
        // The keyboard covers the form rather than squeezing it: squeezing re-centres the
        // form, so it jumped the moment a field was tapped. The form's own bottom space
        // (the keyboard's height) still lets it scroll a covered field into view.
        resizeToAvoidBottomInset: false,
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

  /// Each field's own problem, shown under it. Set when Log in or Create account is pressed;
  /// after that a field re-checks itself as the person types, so the message goes once fixed.
  String? _nameError, _emailError, _passwordError;
  bool _tried = false;

  @override
  void initState() {
    super.initState();
    _error = Auth.instance.signedOutMessage;
  }

  static final _emailPattern = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

  // The same rules as the website and the server: email required and well formed,
  // password at least 8 characters, and a name to create an account.
  String? _checkName(String v) {
    final name = v.trim();
    if (name.isEmpty) return 'Enter your name.';
    if (name.length > 80) return 'Keep your name under 80 characters.';
    return null;
  }

  String? _checkEmail(String v) {
    final email = v.trim();
    if (email.isEmpty) return 'Enter your email address.';
    if (!_emailPattern.hasMatch(email)) {
      return 'Enter a valid email address, like you@example.com.';
    }
    return null;
  }

  String? _checkPassword(String v) {
    if (v.isEmpty) return 'Enter your password.';
    if (v.length < 8) {
      return _mode == AuthMode.signup
          ? 'Use at least 8 characters.'
          : 'Passwords have at least 8 characters.';
    }
    return null;
  }

  bool _validate() {
    setState(() {
      _tried = true;
      _nameError = _mode == AuthMode.signup ? _checkName(_name.text) : null;
      _emailError = _checkEmail(_email.text);
      _passwordError = _checkPassword(_password.text);
    });
    return _nameError == null && _emailError == null && _passwordError == null;
  }

  /// After a first try, a field's message updates as the person types.
  void _recheck(void Function() update) {
    if (_tried) {
      setState(update);
    }
  }

  Future<void> _submit() async {
    FocusManager.instance.primaryFocus?.unfocus();
    if (!_validate()) {
      setState(() => _error = null);
      return;
    }
    final email = _email.text.trim();
    final password = _password.text;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      if (_mode == AuthMode.login) {
        await Auth.instance.logIn(email: email, password: password);
      } else {
        await Auth.instance.signUp(
          name: _name.text.trim(),
          email: email,
          password: password,
        );
      }
      // The app switches to the signed-in screens by itself.
      if (mounted) Navigator.of(context).popUntil((r) => r.isFirst);
    } on ApiError catch (e) {
      setState(() {
        if (e.message.toLowerCase().contains('already registered')) {
          // Belongs to the email field; never says which part of a log in was wrong.
          _emailError =
              'An account with this email already exists. Log in instead.';
        } else if (e.message.toLowerCase().contains(
          'invalid email or password',
        )) {
          _error = 'That email and password don\'t match an account.';
        } else {
          _error = e.message;
        }
      });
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
                // No card: the fields sit straight on the band.
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: AutofillGroup(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          login ? 'Welcome back' : 'Create your account',
                          style: T.title(color: GT.bandInk),
                        ),
                        const SizedBox(height: 20),
                        if (!login) ...[
                          Field(
                            onBand: true,
                            label: 'Name',
                            controller: _name,
                            error: _nameError,
                            onChanged: (v) =>
                                _recheck(() => _nameError = _checkName(v)),
                            autofill: const [AutofillHints.name],
                            action: TextInputAction.next,
                            capitalization: TextCapitalization.words,
                          ),
                          const SizedBox(height: 14),
                        ],
                        Field(
                          onBand: true,
                          label: 'Email',
                          controller: _email,
                          error: _emailError,
                          onChanged: (v) =>
                              _recheck(() => _emailError = _checkEmail(v)),
                          hint: 'you@example.com',
                          keyboard: TextInputType.emailAddress,
                          autofill: const [AutofillHints.email],
                          action: TextInputAction.next,
                        ),
                        const SizedBox(height: 14),
                        Field(
                          onBand: true,
                          label: 'Password',
                          controller: _password,
                          error: _passwordError,
                          onChanged: (v) => _recheck(
                            () => _passwordError = _checkPassword(v),
                          ),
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
                              color: GT.bandInk.withValues(alpha: 0.6),
                            ),
                          ),
                        ),
                        if (_error != null) ...[
                          const SizedBox(height: 12),
                          Text(
                            _error!,
                            style: T.secondary(color: const Color(0xFFFF9C9C)),
                          ),
                        ],
                        const SizedBox(height: 20),
                        Button(
                          _busy
                              ? 'Please wait…'
                              : (login ? 'Log in' : 'Create account'),
                          onTap: _submit,
                          kind: ButtonKind.onBand,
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
                    _tried = false;
                    _nameError = _emailError = _passwordError = null;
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
