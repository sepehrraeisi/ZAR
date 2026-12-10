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

/// Minimal key-value store for unlock opt-in / lease (production uses secure storage).
abstract class ZarUnlockKeyValueStore {
  Future<void> write(String key, String value);
  Future<String?> read(String key);
  Future<void> delete(String key);
}

class ZarSecureUnlockStore implements ZarUnlockKeyValueStore {
  ZarSecureUnlockStore([FlutterSecureStorage? storage])
      : _storage = storage ??
            const FlutterSecureStorage(
              aOptions: AndroidOptions(encryptedSharedPreferences: true),
            );

  final FlutterSecureStorage _storage;

  @override
  Future<void> write(String key, String value) =>
      _storage.write(key: key, value: value);

  @override
  Future<String?> read(String key) => _storage.read(key: key);

  @override
  Future<void> delete(String key) => _storage.delete(key: key);
}

/// In-memory store for unit / widget tests (no platform channels).
class InMemoryZarUnlockStore implements ZarUnlockKeyValueStore {
  final Map<String, String> _data = {};

  @override
  Future<void> write(String key, String value) async {
    _data[key] = value;
  }

  @override
  Future<String?> read(String key) async => _data[key];

  @override
  Future<void> delete(String key) async {
    _data.remove(key);
  }
}

/// Secure opt-in local unlock after a prior successful cloud/session auth.
///
/// Uses OS authentication (Android biometrics / Windows Hello where supported).
/// A boolean from [LocalAuthentication] is **not** a network credential and
/// does not replace owner re-auth for restore / membership / security ops.
///
/// Lease policy (workspace-bound):
/// - Written only after successful OS auth.
/// - Encodes workspace id + absolute UTC expiry.
/// - Invalid when missing, malformed, workspace mismatch, or past expiry.
/// - Cleared on logout / opt-out / explicit revoke.
class ZarBiometricUnlockService {
  ZarBiometricUnlockService({
    LocalAuthentication? auth,
    ZarUnlockKeyValueStore? store,
    this.leaseTtl = const Duration(minutes: 15),
    DateTime Function()? clock,
  })  : _auth = auth ?? LocalAuthentication(),
        _store = store ?? ZarSecureUnlockStore(),
        _clock = clock ?? DateTime.now;

  final LocalAuthentication _auth;
  final ZarUnlockKeyValueStore _store;
  final Duration leaseTtl;
  final DateTime Function() _clock;

  static const _optInPrefix = 'zar_local_unlock_opt_in_v1_';
  static const _leasePrefix = 'zar_local_unlock_lease_v1_';
  static const _leasePayloadVersion = 'v2';

  String _optInKey(String userId, String workspaceId) =>
      '$_optInPrefix${userId.trim()}_${workspaceId.trim()}';

  String _leaseKey(String userId, String workspaceId) =>
      '$_leasePrefix${userId.trim()}_${workspaceId.trim()}';

  Future<bool> isOptedIn({
    required String userId,
    required String workspaceId,
  }) async {
    final raw = await _store.read(_optInKey(userId, workspaceId));
    return raw == '1';
  }

  Future<void> setOptIn({
    required String userId,
    required String workspaceId,
    required bool enabled,
  }) async {
    final key = _optInKey(userId, workspaceId);
    if (enabled) {
      await _store.write(key, '1');
    } else {
      await _store.delete(key);
      await _store.delete(_leaseKey(userId, workspaceId));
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

  /// Marks a workspace-bound lease after successful OS auth.
  Future<void> markLease({
    required String userId,
    required String workspaceId,
  }) async {
    final ws = workspaceId.trim();
    final expiry = _clock().toUtc().add(leaseTtl);
    await _store.write(
      _leaseKey(userId, workspaceId),
      '$_leasePayloadVersion|$ws|${expiry.toIso8601String()}',
    );
  }

  /// True only when lease payload is present, bound to [workspaceId], and unexpired.
  Future<bool> hasValidLease({
    required String userId,
    required String workspaceId,
  }) async {
    final raw = await _store.read(_leaseKey(userId, workspaceId));
    if (raw == null || raw.isEmpty) return false;
    final parts = raw.split('|');
    if (parts.length != 3 || parts[0] != _leasePayloadVersion) {
      // Legacy ISO-only timestamps are not a complete policy — treat as invalid.
      return false;
    }
    if (parts[1].trim() != workspaceId.trim()) return false;
    final expiry = DateTime.tryParse(parts[2]);
    if (expiry == null) return false;
    return !_clock().toUtc().isAfter(expiry.toUtc());
  }

  Future<void> clearLease({
    required String userId,
    required String workspaceId,
  }) async {
    await _store.delete(_leaseKey(userId, workspaceId));
  }

  /// Logout / revoke must clear opt-in lease material for this binding.
  Future<void> invalidate({
    required String userId,
    required String workspaceId,
  }) async {
    await setOptIn(userId: userId, workspaceId: workspaceId, enabled: false);
  }
}
