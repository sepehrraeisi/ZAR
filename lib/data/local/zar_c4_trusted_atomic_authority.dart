/// Trusted C4 atomic authority. Construction is library-private so public
/// callers cannot manufacture posting or persistence capability.
library;

import 'dart:convert';

import '../../domain/accounting/zar_accounting.dart';
import '../../domain/industry/zar_industry_types.dart';
import '../../domain/industry/zar_security_permissions.dart';
import '../../domain/industry/zar_workspace_capabilities.dart';
import '../../domain/zar_amount_parser.dart';
import 'zar_accounting_outbox.dart';
import 'zar_accounting_sqlite.dart';
import 'zar_sqlite_manufactured_purchase_authority.dart';
import 'zar_sync_outbox.dart';

part 'zar_persistent_accounting_repository_impl.dart';

/// Unforgeable C4 atomic capability. Private constructor: only this library
/// can mint an instance, and only [ZarPersistentAccountingRepository.runAtomic]
/// does so for the duration of a trusted C4 command.
final class ZarC4TrustedAtomicAuthority {
  const ZarC4TrustedAtomicAuthority._();
}

ZarC4TrustedAtomicAuthority _issueC4TrustedAtomicAuthority() =>
    const ZarC4TrustedAtomicAuthority._();

/// Public observation only. A `true` result cannot be manufactured by callers.
bool zarIsC4TrustedAtomicAuthority(Object? value) =>
    value is ZarC4TrustedAtomicAuthority;
