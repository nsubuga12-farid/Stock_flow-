import 'dart:io';

/// `local_auth` ships native implementations for these platforms only.
/// Linux desktop is deliberately excluded so it falls back to password login.
bool get hasNativeBiometricSupport =>
    Platform.isAndroid ||
    Platform.isIOS ||
    Platform.isWindows ||
    Platform.isMacOS;
