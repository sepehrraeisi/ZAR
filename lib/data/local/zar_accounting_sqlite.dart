/// Accounting SQLite wrapper.
///
/// Native/IO builds use `package:sqlite3`. Web builds use a stub so
/// `flutter build web` (CI preview) does not pull FFI into the compile graph.
library;

export 'zar_accounting_sqlite_stub.dart'
    if (dart.library.io) 'zar_accounting_sqlite_io.dart';
