import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:local_auth/local_auth.dart';

/// Result of a local unlock attempt — never invents success.
enum ZarLocalUnlockOutcome {
  success,
  canceled,
  failed,
  unavailable,
  notEnrolled,
  lockedOut,
}

/// Secure opt-in local unlock after a prior successful cloud/session auth.
///
/// Uses OS authentication (Android biometrics / Windows Hello where supported).
/// A boolean from [LocalAuthentication] is **not** a network credential and
/// does not replace owner re-auth for restore / membership / security ops.
class ZarBiometricUnlockService {
  ZarBiometricUnlockService({
    LocalAuthentication? auth,
    FlutterSecureStorage? secureStorage,
  })  : _auth = auth ?? LocalAuthentication(),
        _storage = secureStorage ??
            const FlutterSecureStorage(
              aOptions: AndroidOptions(encryptedSharedPreferences: true),
            );

  final LocalAuthentication _auth;
  final FlutterSecureStorage _storage;

  static const _optInPrefix = 'zar_local_unlock_opt_in_v1_';
  static const _leasePrefix = 'zar_local_unlock_lease_v1_';

  String _optInKey(String userId, String workspaceId) =>
      '$_optInPrefix${userId.trim()}_${workspaceId.trim()}';

  String _leaseKey(String userId, String workspaceId) =>
      '$_leasePrefix${userId.trim()}_${workspaceId.trim()}';

  Future<bool> isOptedIn({
    required String userId,
    required String workspaceId,
  }) async {
    final raw = await _storage.read(key: _optInKey(userId, workspaceId));
    return raw == '1';
  }

  Future<void> setOptIn({
    required String userId,
    required String workspaceId,
    required bool enabled,
  }) async {
    final key = _optInKey(userId, workspaceId);
    if (enabled) {
      await _storage.write(key: key, value: '1');
    } else {
      await _storage.delete(key: key);
      await _storage.delete(key: _leaseKey(userId, workspaceId));
    }
  }

  /// Device capability probe — report honestly; never fake hardware.
  Future<bool> deviceSupportsLocalAuth() async {
    try {
      return await _auth.isDeviceSupported();
    } on Object catch (error, stack) {
      debugPrint('ZarBiometricUnlockService.deviceSupportsLocalAuth: $error');
      debugPrint('$stack');
      return false;
    }
  }

  Future<bool> canCheckBiometrics() async {
    try {
      return await _auth.canCheckBiometrics;
    } on Object {
      return false;
    }
  }

  Future<List<BiometricType>> availableBiometrics() async {
    try {
      return await _auth.getAvailableBiometrics();
    } on Object {
      return const [];
    }
  }

  /// Prompt OS unlock. On Windows, biometricOnly is not forced (Hello may use PIN).
  Future<ZarLocalUnlockOutcome> authenticate({
    required String localizedReason,
  }) async {
    try {
      final supported = await deviceSupportsLocalAuth();
      if (!supported) return ZarLocalUnlockOutcome.unavailable;

      final ok = await _auth.authenticate(
        localizedReason: localizedReason,
        options: AuthenticationOptions(
          biometricOnly: defaultTargetPlatform == TargetPlatform.android,
          stickyAuth: true,
          useErrorDialogs: true,
        ),
      );
      return ok ? ZarLocalUnlockOutcome.success : ZarLocalUnlockOutcome.canceled;
    } on Object catch (error) {
      final message = error.toString().toLowerCase();
      if (message.contains('notavailable') ||
          message.contains('not_available')) {
        return ZarLocalUnlockOutcome.unavailable;
      }
      if (message.contains('notenrolled') ||
          message.contains('not_enrolled')) {
        return ZarLocalUnlockOutcome.notEnrolled;
      }
      if (message.contains('lockedout') || message.contains('lockout')) {
        return ZarLocalUnlockOutcome.lockedOut;
      }
      debugPrint('ZarBiometricUnlockService.authenticate: $error');
      return ZarLocalUnlockOutcome.failed;
    }
  }

  /// Marks a short-lived local lease after successful OS auth (UI helper only).
  Future<void> markLease({
    required String userId,
    required String workspaceId,
  }) async {
    await _storage.write(
      key: _leaseKey(userId, workspaceId),
      value: DateTime.now().toUtc().toIso8601String(),
    );
  }

  Future<void> clearLease({
    required String userId,
    required String workspaceId,
  }) async {
    await _storage.delete(key: _leaseKey(userId, workspaceId));
  }

  /// Logout / revoke must clear opt-in lease material for this binding.
  Future<void> invalidate({
    required String userId,
    required String workspaceId,
  }) async {
    await setOptIn(userId: userId, workspaceId: workspaceId, enabled: false);
  }
}
