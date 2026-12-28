import 'dart:convert';

import 'package:crypto/crypto.dart';

import 'zar_accounting_types.dart';

/// Versioned, canonical serialization for accounting commands (client + server).
abstract final class ZarCanonicalAccountingCommand {
  static const schemaVersion = 'acct-cmd-v1';

  /// Stable JSON: sorted object keys, no whitespace variance beyond jsonEncode.
  static String canonicalJson(Map<String, Object?> map) {
    return jsonEncode(_canonicalize(map));
  }

  /// Keys stripped from fingerprints (client-only / non-economic).
  static const _stripKeys = {
    '_debugFailAfterJournal',
    'clientFingerprint',
    'journals',
    'tx14Booking',
  };

  static Object? _canonicalize(Object? value) {
    if (value is Map) {
      final keys = value.keys.map((k) => '$k').toList()..sort();
      final out = <String, Object?>{};
      for (final k in keys) {
        if (_stripKeys.contains(k)) continue;
        final v = value[k];
        if (v == null) continue; // omit null == omitted field
        out[k] = _canonicalize(v);
      }
      return out;
    }
    if (value is List) {
      return [for (final item in value) _canonicalize(item)];
    }
    if (value is BigInt) return value.toString();
    return value;
  }

  /// SHA-256 hex of an already-built command envelope (shared fixtures).
  static String fingerprintEnvelope(Map<String, Object?> envelope) {
    final bytes = utf8.encode(canonicalJson(envelope));
    return sha256.convert(bytes).toString();
  }

  /// SHA-256 hex of canonical payload (workspace + economic type + body).
  static String fingerprint({
    required String workspaceId,
    required ZarSettlementEconomicType economicType,
    required DateTime effectiveAt,
    required Map<String, Object?> payload,
  }) {
    final envelope = <String, Object?>{
      'schemaVersion': schemaVersion,
      'workspaceId': workspaceId.trim(),
      'economicType': economicType.name,
      'effectiveAt': effectiveAt.toUtc().toIso8601String(),
      'payload': payload,
    };
    return fingerprintEnvelope(envelope);
  }

  /// Product digit limit for exact integer toman strings (aligned with PB math).
  static const maxExactIntDigits = 38;

  /// Positive toman as exact integer. Values beyond JS MAX_SAFE_INTEGER are
  /// allowed when carried as decimal strings (not IEEE Number).
  static void assertSafeTomanInteger(BigInt amount, {String field = 'amount'}) {
    if (amount <= BigInt.zero) {
      throw FormatException('$field must be a positive integer toman.');
    }
    final digits = amount.toString().length;
    if (digits > maxExactIntDigits) {
      throw FormatException(
        '$field exceeds product exact integer digit limit ($maxExactIntDigits).',
      );
    }
  }
}
