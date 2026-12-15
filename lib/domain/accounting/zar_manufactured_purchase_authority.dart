import '../industry/zar_security_permissions.dart';
import 'zar_manufactured_piece.dart';
import 'zar_manufactured_pricing.dart';

/// Trusted resolution of sealed catalog + B2 pricing for manufactured purchase.
///
/// Caller-supplied piece/snapshot maps are never authoritative. Implementations
/// must load durable workspace-scoped rows and re-validate fingerprints.
abstract class ZarManufacturedPurchaseAuthority {
  /// Loads and validates durable catalog piece + pricing snapshot.
  ///
  /// Throws [FormatException] when either row is missing, corrupt, foreign,
  /// unauthorized, or identity/fingerprint mismatched.
  ({
    ZarManufacturedPieceRecord catalogPiece,
    ZarManufacturedPricingSnapshot pricingSnapshot,
  }) resolveAuthoritativeBinding({
    required String workspaceId,
    required String identityKey,
    required String pricingSnapshotId,
    required String actorId,
    required ZarUserPermissionSnapshot trustedPermissions,
    Map<String, Object?>? callerCatalogPiece,
    Map<String, Object?>? callerPricingSnapshot,
  });
}
