import 'package:flutter/material.dart';

import '../services/app_state.dart';
import '../widgets/app_button.dart';
import '../widgets/app_choice_chip.dart';
import '../widgets/app_input.dart';
import '../widgets/app_note.dart';
import '../widgets/demo_page.dart';

class AuthScreen extends StatefulWidget {
  const AuthScreen({required this.state, super.key});

  final AppState state;

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  bool _registerMode = false;
  bool _obscurePassword = true;
  final _identifier = TextEditingController();
  final _email = TextEditingController();
  final _phone = TextEditingController();
  final _displayName = TextEditingController();
  final _password = TextEditingController();

  @override
  void dispose() {
    _identifier.dispose();
    _email.dispose();
    _phone.dispose();
    _displayName.dispose();
    _password.dispose();
    super.dispose();
  }

  void _setMode(bool registerMode) {
    setState(() => _registerMode = registerMode);
    widget.state.clearAuthError();
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    final wasRegister = _registerMode;
    final ok = wasRegister
        ? await widget.state.register(
            email: _email.text,
            phoneNumber: _phone.text,
            displayName: _displayName.text,
            password: _password.text,
          )
        : await widget.state.login(_identifier.text, _password.text);
    if (!mounted || !ok) return;

    final user = widget.state.session?.user;
    final label =
        user?.displayName ?? user?.email ?? user?.phoneNumber ?? 'your account';
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          wasRegister ? 'Account created for $label.' : 'Signed in as $label.',
        ),
      ),
    );

    if (widget.state.isOrganization) {
      widget.state.navigateTab('dashboard');
    } else if (widget.state.previousScreen == null ||
        widget.state.previousScreen == 'welcome') {
      widget.state.navigateTab('home');
    } else {
      widget.state.goBack();
    }
  }

  @override
  Widget build(BuildContext context) {
    final passwordToggle = IconButton(
      tooltip: _obscurePassword ? 'Show password' : 'Hide password',
      onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
      icon: Icon(
        _obscurePassword
            ? Icons.visibility_outlined
            : Icons.visibility_off_outlined,
      ),
    );

    return DemoPage(
      state: widget.state,
      kicker: 'Account',
      title: _registerMode ? 'Create your account' : 'Sign in to Netsa',
      description:
          'Optional account for syncing trusted contacts, referrals, and organization workspaces.',
      children: [
        Wrap(
          children: [
            AppChoiceChip(
              label: 'Sign in',
              selected: !_registerMode,
              onTap: () => _setMode(false),
            ),
            AppChoiceChip(
              label: 'Create account',
              selected: _registerMode,
              onTap: () => _setMode(true),
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (_registerMode) ...[
          AppInput(
            controller: _displayName,
            label: 'Display name (optional)',
            hint: 'How you prefer to be addressed',
            onChanged: (_) => widget.state.clearAuthError(),
          ),
          AppInput(
            controller: _email,
            label: 'Email',
            hint: 'name@example.com (optional if phone provided)',
            keyboardType: TextInputType.emailAddress,
            onChanged: (_) => widget.state.clearAuthError(),
          ),
          AppInput(
            controller: _phone,
            label: 'Ethiopian phone number',
            hint: '+251911123456 or 0911123456',
            keyboardType: TextInputType.phone,
            onChanged: (_) => widget.state.clearAuthError(),
          ),
          AppInput(
            controller: _password,
            label: 'Password (min 12 characters)',
            obscureText: _obscurePassword,
            suffixIcon: passwordToggle,
            onChanged: (_) => widget.state.clearAuthError(),
          ),
        ] else ...[
          AppInput(
            controller: _identifier,
            label: 'Email or phone number',
            hint: 'name@example.com or 0911123456',
            onChanged: (_) => widget.state.clearAuthError(),
          ),
          AppInput(
            controller: _password,
            label: 'Password',
            obscureText: _obscurePassword,
            suffixIcon: passwordToggle,
            onChanged: (_) => widget.state.clearAuthError(),
          ),
        ],
        if (widget.state.authError case final error?)
          AppNote(error, icon: Icons.error_outline),
        if (widget.state.authLoading) ...[
          const LinearProgressIndicator(),
          const SizedBox(height: 8),
        ],
        AppButton(
          label: widget.state.authLoading
              ? 'Please wait…'
              : (_registerMode ? 'Create account' : 'Sign in'),
          onPressed: widget.state.authLoading ? null : _submit,
        ),
        AppButton(
          label: 'Continue without an account',
          variant: AppButtonVariant.light,
          onPressed: () => widget.state.navigateTab('home'),
        ),
        const AppNote(
          'You can browse support pathways, AI guidance, and threat screening without signing in.',
          icon: Icons.info_outline,
        ),
      ],
    );
  }
}
