/// Opens the device-local Drift + accounting SQLite bundle.
///
/// Web uses Drift-only plaintext (encryption stub) without FFI sqlite3.
library;

export 'zar_unified_local_open_stub.dart'
    if (dart.library.io) 'zar_unified_local_open_io.dart';
