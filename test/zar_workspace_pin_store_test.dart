import 'package:flutter_app/features/auth/zar_token_store.dart';
import 'package:flutter_app/features/auth/zar_workspace_pin_store.dart';
import 'package:flutter_test/flutter_test.dart';

class _MemoryTokens implements ZarTokenStore {
  final map = <String, String>{};

  @override
  Future<String?> read(String key) async => map[key];

  @override
  Future<void> write(String key, String value) async => map[key] = value;

  @override
  Future<void> delete(String key) async => map.remove(key);
}

void main() {
  test('write/read round-trips trimmed workspace id', () async {
    final tokens = _MemoryTokens();
    final store = ZarWorkspacePinStore(tokenStore: tokens);

    await store.write('  ws-abc  ');
    expect(await store.read(), 'ws-abc');
    expect(tokens.map[ZarWorkspacePinStore.workspaceKey], 'ws-abc');
  });

  test('blank write is a no-op', () async {
    final tokens = _MemoryTokens();
    final store = ZarWorkspacePinStore(tokenStore: tokens);

    await store.write('   ');
    expect(await store.read(), isNull);
  });

  test('clear removes pin', () async {
    final tokens = _MemoryTokens();
    final store = ZarWorkspacePinStore(tokenStore: tokens);
    await store.write('ws1');
    await store.clear();
    expect(await store.read(), isNull);
  });
}
