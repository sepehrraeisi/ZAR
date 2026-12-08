import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_app/data/local/zar_accounting_sqlite.dart';

void main() {
  test('lab accounting snapshot with empty CoA applies without degrade', () async {
    final path = Platform.environment['ZAR_LAB_ACCT_SNAPSHOT'];
    final file = File(
      path ??
          r'C:\Users\simin\AppData\Local\Temp\zar-p4\acct-snapshot.json',
    );
    if (!file.existsSync()) {
      // Keep suite green when lab artifact is absent (CI).
      return;
    }
    final server = Map<String, Object?>.from(
      jsonDecode(await file.readAsString()) as Map,
    );
    // Reproduce lab: empty accounts, possibly empty periods.
    server['accounts'] = <Object?>[];
    final db = await ZarAccountingSqlite.openUnifiedMemory();
    addTearDown(db.close);
    expect(
      () => db.applyServerAccountingSnapshot(
        server,
        workspaceId: 'wsx0hutqseq4xdub3',
      ),
      returnsNormally,
    );
    expect(db.hasAccounts('wsx0hutqseq4xdub3'), isTrue);
  });
}
