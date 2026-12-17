// Resolves to the native or web implementation at compile time.
export 'biometric_platform_web.dart' if (dart.library.io) 'biometric_platform_io.dart';
