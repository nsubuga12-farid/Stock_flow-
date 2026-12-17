import 'dart:math';

import 'package:local_auth/local_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'biometric_platform.dart' show hasNativeBiometricSupport;

/// Thin wrapper around the native biometric prompt plus the small amount of
/// state the app needs to remember the user's opt-in and device credential.
///
/// `local_auth` only proves that the person holding the device is the device
/// owner. The resulting [deviceToken] is what gets linked to the backend
/// WebAuthn endpoints; real passkey cryptography needs a platform
/// authenticator, so the credential is generated and stored locally here.
class BiometricService {
  BiometricService({LocalAuthentication? localAuthentication})
      : _localAuthentication = localAuthentication ?? LocalAuthentication();

  static const String enabledKey = 'stockflow_biometric_enabled';
  static const String deviceTokenKey = 'stockflow_biometric_device_token';
  static const String unsupportedMessage =
      'Biometric login is not supported on this device. Please use your password.';

  final LocalAuthentication _localAuthentication;

  /// True only where a biometric / device-credential prompt exists
  /// (Android, iOS, Windows). Linux desktop and web return false.
  Future<bool> isSupported() async {
    if (!hasNativeBiometricSupport) return false;
    try {
      // Never let a platform that cannot answer leave the UI in a spinner.
      return await _localAuthentication
          .isDeviceSupported()
          .timeout(const Duration(milliseconds: 500));
    } catch (_) {
      // MissingPluginException, timeout or a missing platform implementation.
      return false;
    }
  }

  /// True when the device actually has biometrics enrolled, not just a PIN.
  Future<bool> hasEnrolledBiometrics() async {
    if (!hasNativeBiometricSupport) return false;
    try {
      return (await _localAuthentication.getAvailableBiometrics()).isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  Future<bool> isEnabled() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(enabledKey) ?? false;
  }

  Future<void> setEnabled(bool enabled) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(enabledKey, enabled);
  }

  /// Stable per-install credential passed to the WebAuthn endpoints. Created
  /// once and reused so a biometric login always maps to the same device.
  Future<String> deviceToken() async {
    final prefs = await SharedPreferences.getInstance();
    final stored = prefs.getString(deviceTokenKey);
    if (stored != null && stored.isNotEmpty) return stored;
    final token = _newToken();
    await prefs.setString(deviceTokenKey, token);
    return token;
  }

  Future<void> clear() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(enabledKey);
    await prefs.remove(deviceTokenKey);
  }

  /// Shows the native Face ID / fingerprint prompt. Returns false when the
  /// user cancels; genuine platform errors are surfaced to the caller.
  Future<bool> authenticate() => _localAuthentication.authenticate(
        localizedReason: 'Verify your identity to sign in to StockFlow',
        biometricOnly: true,
        persistAcrossBackgrounding: true,
      );

  static String _newToken() {
    final random = Random.secure();
    return List<int>.generate(32, (_) => random.nextInt(256))
        .map((byte) => byte.toRadixString(16).padLeft(2, '0'))
        .join();
  }
}
