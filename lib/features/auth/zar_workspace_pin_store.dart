import 'zar_token_store.dart';

/// Persists the last-resolved cloud workspace id for offline cold-start.
class ZarWorkspacePinStore {
  ZarWorkspacePinStore({ZarTokenStore? tokenStore})
    : _tokens = tokenStore ?? ZarSecureTokenStore();

  final ZarTokenStore _tokens;

  static const workspaceKey = 'zar_pb_workspace_id';

  Future<String?> read() async {
    final value = await _tokens.read(workspaceKey);
    final trimmed = value?.trim();
    if (trimmed == null || trimmed.isEmpty) return null;
    return trimmed;
  }

  Future<void> write(String workspaceId) async {
    final trimmed = workspaceId.trim();
    if (trimmed.isEmpty) return;
    await _tokens.write(workspaceKey, trimmed);
  }

  Future<void> clear() => _tokens.delete(workspaceKey);
}
