/// Posts through the in-process engine then commits effects in SQLite.
/// After reopen, bootstrap hydrates the in-memory store from SQLite (SoT).
library;

export 'zar_c4_trusted_atomic_authority.dart'
    show ZarPersistentAccountingRepository;
