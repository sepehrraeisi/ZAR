import 'zar_accounting_sqlite.dart';
import 'zar_local_database.dart';

/// One on-disk SQLite connection shared by Drift ops and zar_acct_* tables.
class ZarUnifiedLocalBundle {
  ZarUnifiedLocalBundle({
    required this.local,
    required this.accounting,
  });

  final ZarLocalDatabase local;
  final ZarAccountingSqlite accounting;

  Future<void> close() async {
    // Accounting owns closing Drift + raw when ownsDatabase is true.
    accounting.close();
  }
}
