import 'package:flutter/material.dart';

import '../api_service.dart';
import '../biometric_service.dart';
import '../theme.dart';
import '../widgets/common/common.dart';

class LoginScreen extends StatefulWidget {
  final ApiService api;
  final ValueChanged<AuthResult> onAuthenticated;

  const LoginScreen({
    super.key,
    required this.api,
    required this.onAuthenticated,
  });

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _name = TextEditingController();
  final _formKey = GlobalKey<FormState>();
  bool _registering = false;
  bool _obscure = true;
  bool _busy = false;
  bool _biometricBusy = false;
  String? _error;
  final BiometricService _biometric = BiometricService();

  // Replaces the old contains('@') && contains('.') check, which accepted
  // malformed addresses such as "a@b.".
  static final RegExp _emailPattern = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]{2,}$');

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    _name.dispose();
    super.dispose();
  }

  String? _validateEmail(String? value) {
    final text = value?.trim() ?? '';
    if (text.isEmpty) return 'Enter your email address';
    if (!_emailPattern.hasMatch(text)) return 'Enter a valid email address';
    return null;
  }

  String? _validatePassword(String? value) {
    final text = value ?? '';
    if (text.isEmpty) return 'Enter your password';
    if (text.length < 6) return 'Password must be at least 6 characters';
    return null;
  }

  String? _validateName(String? value) {
    final text = value?.trim() ?? '';
    if (text.isEmpty) return 'Enter your name';
    return null;
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final result = _registering
          ? await widget.api.register(
              name: _name.text.trim(),
              email: _email.text.trim(),
              password: _password.text,
            )
          : await widget.api.login(_email.text.trim(), _password.text);
      if (!mounted) return;
      widget.onAuthenticated(result);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Unable to sign in. Check the backend connection.');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Hybrid flow: WebAuthn challenge -> native biometric prompt -> mock
  /// assertion -> JWT session. Any failure leaves the password form usable and
  /// explains the fallback in a SnackBar.
  Future<void> _signInWithBiometrics() async {
    if (_biometricBusy) return;
    setState(() {
      _biometricBusy = true;
      _error = null;
    });
    try {
      if (!await _biometric.isSupported()) {
        _showBiometricMessage(BiometricService.unsupportedMessage);
        return;
      }
      final result = await widget.api.webauthnLoginWithBiometrics(
        authenticate: _biometric.authenticate,
      );
      if (!mounted) return;
      widget.onAuthenticated(result);
    } on BiometricAuthException catch (e) {
      _showBiometricMessage(e.message);
    } on ApiException catch (e) {
      _showBiometricMessage(
        'Biometric sign-in was rejected by the server: ${e.message}. '
        'Please use your password.',
      );
    } catch (_) {
      _showBiometricMessage(
        'Biometric sign-in failed. Please use your password.',
      );
    } finally {
      if (mounted) setState(() => _biometricBusy = false);
    }
  }

  void _showBiometricMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  void _toggleMode() {
    setState(() {
      _registering = !_registering;
      _error = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [AppColors.navyDeep, AppColors.navy, AppColors.blueDark],
          ),
        ),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(22, 24, 22, 28),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 460),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const BrandMark(size: 58),
                    const SizedBox(height: 15),
                    const Text(
                      'STOCKFLOW',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 24,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 2.2,
                      ),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Scan  •  Sync  •  Alert',
                      style: TextStyle(
                        color: Color(0xFF78E2C0),
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1,
                      ),
                    ),
                    const SizedBox(height: 26),
                    Container(
                      padding: const EdgeInsets.all(22),
                      decoration: BoxDecoration(
                        color: surfaceOf(context),
                        borderRadius: BorderRadius.circular(26),
                        boxShadow: [
                          BoxShadow(
                            color: AppColors.navyDeep.withValues(alpha: .28),
                            blurRadius: 30,
                            offset: const Offset(0, 14),
                          )
                        ],
                      ),
                      child: Form(
                        key: _formKey,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              _registering ? 'Create your account' : 'Welcome back',
                              style: Theme.of(context)
                                  .textTheme
                                  .headlineSmall
                                  ?.copyWith(fontWeight: FontWeight.w900),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              _registering
                                  ? 'New accounts are created with the USER role.'
                                  : 'Sign in to manage your inventory.',
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                            const SizedBox(height: 22),
                            if (_registering) ...[
                              AppTextField(
                                label: 'Full name',
                                controller: _name,
                                validator: _validateName,
                                autofillHints: AppTextField.nameHints,
                                textCapitalization: TextCapitalization.words,
                                prefixIcon: const Icon(Icons.person_outline_rounded),
                              ),
                              const SizedBox(height: 12),
                            ],
                            AppTextField(
                              label: 'Email address',
                              controller: _email,
                              keyboardType: TextInputType.emailAddress,
                              autocorrect: false,
                              validator: _validateEmail,
                              autofillHints: AppTextField.emailHints,
                              prefixIcon: const Icon(Icons.alternate_email_rounded),
                            ),
                            const SizedBox(height: 12),
                            AppTextField(
                              label: 'Password',
                              controller: _password,
                              obscureText: _obscure,
                              validator: _validatePassword,
                              autofillHints: _registering
                                  ? AppTextField.newPasswordHints
                                  : AppTextField.passwordHints,
                              onSubmitted: (_) => _submit(),
                              prefixIcon: const Icon(Icons.lock_outline_rounded),
                              suffixIcon: IconButton(
                                tooltip: _obscure ? 'Show password' : 'Hide password',
                                icon: Icon(_obscure
                                    ? Icons.visibility_outlined
                                    : Icons.visibility_off_outlined),
                                onPressed: () =>
                                    setState(() => _obscure = !_obscure),
                              ),
                            ),
                            if (_error != null) ...[
                              const SizedBox(height: 13),
                              Semantics(
                                liveRegion: true,
                                child: Container(
                                  padding: const EdgeInsets.all(11),
                                  decoration: BoxDecoration(
                                    color: AppColors.errorContainer,
                                    borderRadius: BorderRadius.circular(13),
                                  ),
                                  child: Row(children: [
                                    const Icon(Icons.error_outline_rounded,
                                        color: AppColors.error, size: 18),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        _error!,
                                        style: const TextStyle(
                                          color: AppColors.error,
                                          fontSize: 14,
                                          fontWeight: FontWeight.w600),
                                      ),
                                    ),
                                  ]),
                                ),
                              ),
                            ],
                            const SizedBox(height: 19),
                            AppButton(
                              label: _registering ? 'Create account' : 'Sign in',
                              onPressed: _submit,
                              loading: _busy,
                              expanded: true,
                              semanticsLabel: _registering
                                  ? 'Create account'
                                  : 'Sign in to StockFlow',
                            ),
                            const SizedBox(height: 12),
                            AppButton(
                              label: _registering
                                  ? 'Already have an account? Sign in'
                                  : 'New to StockFlow? Create an account',
                              icon: _registering
                                  ? Icons.login_rounded
                                  : Icons.person_add_alt_1_rounded,
                              variant: AppButtonVariant.tonal,
                              onPressed: _toggleMode,
                              expanded: true,
                              semanticsLabel: _registering
                                  ? 'Switch to sign in'
                                  : 'Register a new StockFlow account',
                            ),
                            if (!_registering) ...[
                              const SizedBox(height: 16),
                              Row(children: [
                                const Expanded(child: Divider(height: 1)),
                                Padding(
                                  padding: const EdgeInsets.symmetric(horizontal: 10),
                                  child: Text(
                                      'or', style: Theme.of(context).textTheme.labelSmall),
                                ),
                                const Expanded(child: Divider(height: 1)),
                              ]),
                              const SizedBox(height: 12),
                              AppButton(
                                label: 'Sign in with Face ID / Fingerprint',
                                icon: Icons.fingerprint_rounded,
                                variant: AppButtonVariant.outlined,
                                onPressed: _signInWithBiometrics,
                                loading: _biometricBusy,
                                expanded: true,
                                semanticsLabel:
                                    'Sign in with Face ID or fingerprint',
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

}
