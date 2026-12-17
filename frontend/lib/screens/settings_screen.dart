import 'package:flutter/material.dart';

import '../api_service.dart';
import '../biometric_service.dart';
import '../theme.dart';

/// Account preferences. Exposed as the last tab so biometric opt-in is
/// reachable from both USER and ADMIN accounts.
class SettingsScreen extends StatefulWidget {
  final BiometricService biometric;
  final ApiService api;

  const SettingsScreen({
    super.key,
    required this.biometric,
    required this.api,
  });

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool _checking = true;
  bool _supported = false;
  bool _enabled = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final supported = await widget.biometric.isSupported();
    final enabled = await widget.biometric.isEnabled();
    if (!mounted) return;
    setState(() {
      _supported = supported;
      // Never leave the toggle on for a device that cannot honour it.
      _enabled = supported && enabled;
      _checking = false;
    });
  }

  Future<void> _onChanged(bool value) async {
    if (!_supported) {
      _showUnsupported();
      return;
    }
    // Registration must succeed on the backend before the toggle is turned
    // on. Turning it off is always allowed.
    if (value) {
      try {
        await widget.api.webauthnRegisterWithBiometrics(
          authenticate: widget.biometric.authenticate,
        );
      } on BiometricAuthException catch (e) {
        _showMessage(e.message);
        return;
      } on ApiException catch (e) {
        _showMessage(
          'Could not register biometric login: ${e.message}. Please try again.',
        );
        return;
      } catch (_) {
        _showMessage('Could not register biometric login. Please try again.');
        return;
      }
    }
    await widget.biometric.setEnabled(value);
    if (!mounted) return;
    setState(() => _enabled = value);
    _showMessage(
      value ? 'Biometric login is enabled.' : 'Biometric login disabled.',
    );
  }

  void _showUnsupported() =>
      _showMessage(BiometricService.unsupportedMessage);

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  @override
  Widget build(BuildContext context) => CustomScrollView(slivers: [
        const SliverToBoxAdapter(
          child: PageHeader(
            title: 'Settings',
            subtitle: 'Manage how you sign in to StockFlow.',
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
          sliver: SliverList.list(children: [
            const SectionTitle('Security'),
            const SizedBox(height: 10),
            Panel(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Semantics(
                  container: true,
                  // ListTile paints its ink on the nearest Material ancestor.
                  child: Material(
                    color: Colors.transparent,
                    child: SwitchListTile(
                      secondary: Icon(Icons.fingerprint_rounded,
                          color: _supported ? AppColors.blue : mutedOf(context),
                          size: 24),
                      title: const Text('Enable Biometric Login'),
                      subtitle: Text(_supported
                          ? 'Use Face ID or fingerprint to sign in faster.'
                          : 'This device does not support biometric sign-in.'),
                      value: _enabled,
                      onChanged: _checking ? null : _onChanged,
                      contentPadding: EdgeInsets.zero,
                    ),
                  ),
                ),
                if (!_checking && _enabled) ...[
                  const SizedBox(height: 8),
                  Row(children: [
                    Icon(Icons.verified_user_rounded,
                        color: AppColors.success, size: 18),
                    const SizedBox(width: 7),
                    const Text(
                      'Biometric login is enabled',
                      style: TextStyle(
                          color: AppColors.success,
                          fontSize: 14,
                          fontWeight: FontWeight.w700),
                    ),
                  ]),
                ],
                if (!_checking && !_supported) ...[
                  const SizedBox(height: 6),
                  Text(
                    BiometricService.unsupportedMessage,
                    style: Theme.of(context)
                        .textTheme
                        .bodySmall
                        ?.copyWith(color: mutedOf(context), height: 1.4),
                  ),
                ],
              ]),
            ),
            const SizedBox(height: 20),
            Panel(
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Icon(Icons.lock_outline_rounded,
                    color: AppColors.blue, size: 21),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Your credentials stay on this device',
                          style: Theme.of(context)
                              .textTheme
                              .titleSmall
                              ?.copyWith(fontWeight: FontWeight.w800)),
                      const SizedBox(height: 4),
                      Text(
                        'Biometrics only unlock a device credential that is '
                        'linked to your StockFlow account. You can still sign '
                        'in with your email and password at any time.',
                        style: Theme.of(context)
                            .textTheme
                            .bodySmall
                            ?.copyWith(color: mutedOf(context), height: 1.45),
                      ),
                    ],
                  ),
                ),
              ]),
            ),
          ]),
        ),
      ]);
}
