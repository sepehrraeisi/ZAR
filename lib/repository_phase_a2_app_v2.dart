import 'dart:async';
import 'dart:io';

import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_native_contact_picker/flutter_native_contact_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shamsi_date/shamsi_date.dart';

import 'app_core.dart';
import 'application/accounting/zar_application_accounting.dart';
import 'application/persisted_reminder_coordinator.dart';
import 'application/canonical_home_obligations_projector.dart';
import 'application/operational_dashboard_projector.dart';
import 'application/operational_inventory_projector.dart';
import 'application/zar_auto_backup.dart';
import 'application/zar_backup_manager.dart';
import 'application/zar_legacy_presentation_bridge.dart';
import 'application/zar_cash_projector.dart';
import 'application/zar_phase_a2_store.dart';
import 'application/zar_workspace_epoch_watcher.dart';
import 'application/zar_write_coordinator.dart';
import 'data/local/zar_accounting_sqlite.dart';
import 'data/local/zar_persistent_accounting_repository.dart';
import 'features/industry/zar_industry_configuration_repository.dart';
import 'data/pocketbase/zar_cloud_offline_repository.dart';
import 'data/pocketbase/zar_pocketbase_client.dart';
import 'data/pocketbase/zar_workspace_membership.dart';
import 'data/zar_domain_repository.dart';
import 'domain/accounting/zar_accounting.dart';
import 'domain/industry/zar_industry.dart';
import 'domain/zar_cashbox.dart';
import 'domain/zar_amount_formatter.dart';
import 'domain/zar_amount_parser.dart';
import 'domain/zar_domain_models.dart';
import 'domain/zar_reminder_plan.dart';
import 'domain/zar_payment_allocation.dart';
import 'application/customer_operational_balance_projector.dart';
import 'application/customer_position_projector.dart';
import 'features/settlements/payment_allocation_sheet.dart';
import 'features/editors/confirmed_editors.dart';
import 'features/auth/zar_device_attribution_store.dart';
import 'features/auth/zar_local_unlock_host.dart';
import 'features/auth/zar_pending_invites_host.dart';
import 'features/backup/backup_screen.dart';
import 'features/theme/zar_brand.dart';
import 'features/coins/coin_catalog_screen.dart';
import 'features/currencies/currency_catalog_screen.dart';
import 'features/editors/confirmed_quick_add_sheet.dart';
import 'features/history/operational_history_screen.dart';
import 'features/industry/zar_industry_prefs_store.dart';
import 'features/industry/zar_lab_industry_profile.dart';
import 'features/notifications/native_notification_runtime.dart';
import 'features/inventory/cashbox_catalog_screen.dart';
import 'features/inventory/cashbox_screen.dart';
import 'features/inventory/zar_observational_stocktake_sheet.dart';
import 'features/inventory/operational_inventory_screen.dart';
import 'features/inventory/zar_active_cashbox_prefs.dart';
import 'features/inventory/zar_cashbox_picker_field.dart';
import 'features/notifications/notification_center.dart';
import 'features/notifications/notification_content_policy.dart';
import 'features/backup/backup_file_service.dart';
import 'features/people/archived_people_screen.dart';
import 'features/people/operational_people_screen.dart';
import 'features/reminders/record_reminder_registry.dart';
import 'features/reminders/reminder_model.dart';
import 'features/reminders/reminder_plan_editor.dart';
import 'features/reports/financial_reports_hub_screen.dart';
import 'features/reports/operational_daily_report_screen.dart';
import 'features/accounting/zar_accounting_mode_prefs.dart';
import 'features/accounting/zar_e2h_bank_check_screen.dart';
import 'features/experience/zar_experience_mode_toggle.dart';
import 'features/home/zar_home_layout_prefs.dart';
import 'features/home/zar_home_widget_dashboard.dart';
import 'features/home/zar_home_widget_models.dart';
import 'features/home/zar_home_widget_registry.dart';
import 'features/settlements/operational_pending_screen.dart';
import 'features/settlements/repository_settlement_action_sheet.dart';
import 'features/theme/zar_appearance.dart';
import 'features/theme/zar_appearance_prefs.dart';
import 'features/theme/zar_appearance_settings_screen.dart';
import 'main_phase_a2.dart' show PhaseA2HomeScreen, isRecordOverdueAt;
import 'data/zar_preview_repository.dart';
import 'domain/zar_id_generator.dart';

/// Phase A.2 live shell with persisted reminder editing and confirmed editor
/// writes wired into the approved Persian-first UI.
class RepositoryZarPlusAppV2 extends StatefulWidget {
  const RepositoryZarPlusAppV2({
    super.key,
    this.repository,
    this.businessId = 'preview-business',
    this.account,
    this.syncStatus,
    this.workspaceMembership,
    this.onSwitchWorkspace,
    this.accountingDb,
    this.enableLocalUnlock = false,
  });

  final ZarDomainRepository? repository;
  final String businessId;
  final ZarAccountSection? account;
  final ValueListenable<ZarCloudSyncStatus>? syncStatus;
  final ZarWorkspaceMembershipClient? workspaceMembership;
  final Future<void> Function(String workspaceId)? onSwitchWorkspace;

  /// Shared persistent accounting DB (same SQLite file as ops). Required for
  /// foundation-enabled production shell; null only for preview/widget tests.
  final ZarAccountingSqlite? accountingDb;

  /// When true (cloud shell), local unlock host wraps [home] inside MaterialApp.
  final bool enableLocalUnlock;

  @override
  State<RepositoryZarPlusAppV2> createState() => _RepositoryZarPlusAppV2State();
}

class _RepositoryZarPlusAppV2State extends State<RepositoryZarPlusAppV2> {
  final ZarAppearancePrefs _appearancePrefs = ZarAppearancePrefs();
  ZarAppearanceSettings _appearance = const ZarAppearanceSettings();

  @override
  void initState() {
    super.initState();
    unawaited(_loadAppearance());
  }

  Future<void> _loadAppearance() async {
    final userId = widget.account?.userId?.trim() ?? '';
    if (userId.isEmpty) return;
    try {
      final next = await _appearancePrefs
          .read(userId)
          .timeout(const Duration(milliseconds: 250));
      if (!mounted) return;
      setState(() => _appearance = next);
    } catch (_) {
      // Best-effort; Atelier/system defaults remain.
    }
  }

  Future<void> _setAppearance(ZarAppearanceSettings next) async {
    setState(() => _appearance = next);
    final userId = widget.account?.userId?.trim() ?? '';
    if (userId.isEmpty) return;
    try {
      await _appearancePrefs.write(userId, next);
    } catch (_) {
      // Persistence best-effort under tests without platform channels.
    }
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: zarProductBrandName,
      locale: const Locale('fa', 'IR'),
      supportedLocales: const [Locale('fa', 'IR'), Locale('en', 'US')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      theme: _theme(Brightness.light),
      darkTheme: _theme(Brightness.dark),
      themeMode: _appearance.themeMode,
      builder: (context, child) => Directionality(
        textDirection: TextDirection.rtl,
        child: ValueListenableBuilder<String>(
          valueListenable: zarActiveShopName,
          builder: (context, shopName, _) => ZarShopScope(
            shopName: shopName,
            child: child ?? const SizedBox.shrink(),
          ),
        ),
      ),
      home: _wrapLocalUnlock(
        child: _wrapPendingInvites(
          membership: widget.workspaceMembership,
          onSwitchWorkspace: widget.onSwitchWorkspace,
          child: _RepositoryPhaseA2ShellV2(
            repository: widget.repository ?? buildPhaseA2PreviewRepository(),
            businessId: widget.businessId,
            account: widget.account,
            syncStatus: widget.syncStatus,
            workspaceMembership: widget.workspaceMembership,
            onSwitchWorkspace: widget.onSwitchWorkspace,
            accountingDb: widget.accountingDb,
            appearance: _appearance,
            onAppearanceChanged: _setAppearance,
          ),
        ),
      ),
    );
  }

  /// Local unlock needs Navigator/Theme from this [MaterialApp].
  Widget _wrapLocalUnlock({required Widget child}) {
    if (!widget.enableLocalUnlock) return child;
    final userId = widget.account?.userId?.trim() ?? '';
    final workspaceId = widget.businessId.trim();
    if (userId.isEmpty || workspaceId.isEmpty) return child;
    return ZarLocalUnlockHost(
      userId: userId,
      workspaceId: workspaceId,
      onRequestOnlineLogin: () async {
        final signOut = widget.account?.onSignOut;
        if (signOut != null) await signOut();
      },
      child: child,
    );
  }

  ThemeData _theme(Brightness brightness) => zarBuildThemeForFamily(
        brightness: brightness,
        family: _appearance.family,
        reduceTransparency: _appearance.reduceTransparency,
      );

  /// Invite UI needs Navigator/Directionality from [MaterialApp], so it wraps
  /// [home] rather than sitting above this widget.
  Widget _wrapPendingInvites({
    required ZarWorkspaceMembershipClient? membership,
    required Future<void> Function(String workspaceId)? onSwitchWorkspace,
    required Widget child,
  }) {
    final client = membership;
    final switcher = onSwitchWorkspace;
    if (client == null || switcher == null) return child;
    return ZarPendingInvitesHost(
      membership: client,
      onActiveWorkspaceChanged: switcher,
      child: child,
    );
  }
}

class _RepositoryPhaseA2ShellV2 extends StatefulWidget {
  const _RepositoryPhaseA2ShellV2({
    required this.repository,
    required this.businessId,
    this.account,
    this.syncStatus,
    this.workspaceMembership,
    this.onSwitchWorkspace,
    this.accountingDb,
    this.appearance = const ZarAppearanceSettings(),
    this.onAppearanceChanged,
  });

  final ZarDomainRepository repository;
  final String businessId;
  final ZarAccountSection? account;
  final ValueListenable<ZarCloudSyncStatus>? syncStatus;
  final ZarWorkspaceMembershipClient? workspaceMembership;
  final Future<void> Function(String workspaceId)? onSwitchWorkspace;
  final ZarAccountingSqlite? accountingDb;
  final ZarAppearanceSettings appearance;
  final ValueChanged<ZarAppearanceSettings>? onAppearanceChanged;

  @override
  State<_RepositoryPhaseA2ShellV2> createState() =>
      _RepositoryPhaseA2ShellV2State();
}

class _RepositoryPhaseA2ShellV2State extends State<_RepositoryPhaseA2ShellV2>
    with WidgetsBindingObserver {
  late final _bridge = ZarLegacyPresentationBridge(
    businessId: widget.businessId,
    userId: widget.account?.userId?.trim().isNotEmpty == true
        ? widget.account!.userId!.trim()
        : 'local-user',
  );

  late final ZarPhaseA2Store _store = ZarPhaseA2Store(
    repository: widget.repository,
    bridge: _bridge,
  );
  final RecordReminderRegistry _registry = RecordReminderRegistry();
  final ZarWriteCoordinator _writes = ZarWriteCoordinator();
  late final PersistedReminderCoordinator _persistedReminders =
      PersistedReminderCoordinator(
        store: _store,
        registry: _registry,
        personName: _store.personName,
      );
  late final ZarBackupManager _backupManager = ZarBackupManager(
    repository: widget.repository,
    store: _store,
    businessId: widget.businessId,
    reconcileRemindersAfterRestore: () =>
        _persistedReminders.reconcileAfterReplacement(records),
    accountingDbProvider: () => widget.accountingDb ?? _accountingDb,
    requireAccountingComplete: widget.accountingDb != null ||
        const bool.fromEnvironment(
          'ZAR_ACCOUNTING_FOUNDATION_LAB',
          defaultValue: false,
        ),
    // Signed-in cloud account: format-complete backups still need owner secret.
    requireOwnerConfirmation: widget.account != null,
    loadLocalSnapshotForBackup: () async {
      final repo = widget.repository;
      if (repo is ZarCloudOfflineRepository) {
        return repo.loadLocalMirrorSnapshot();
      }
      return repo.loadCompleteSnapshot();
    },
    loadUiPreferences: () {
      // Non-secret industry / UX prefs only (never credentials).
      return <String, Object?>{
        'homeActiveCashboxId': _homeActiveCashboxId,
        if (_homeLayout != null) 'homeLayoutV1': _homeLayout!.toMap(),
      };
    },
    onAccountingRestored: () {
      final accounting = _accountingRepo;
      if (accounting != null && accounting.isReady) {
        accounting.rehydrateFromSqlite();
      }
      _bindAccountingSnapshotHydrate();
    },
  );
  ZarWorkspaceEpochWatcher? _epochWatcher;

  late ZarNotificationPreferences _notificationPreferences;
  final ZarDeviceAttributionStore _deviceAttribution =
      ZarDeviceAttributionStore();
  final ZarActiveCashboxPrefs _activeCashboxPrefs = ZarActiveCashboxPrefs();
  final ZarIndustryPrefsStore _industryPrefs = ZarIndustryPrefsStore();
  final ZarLabIndustryProfilePrefs _labIndustryPrefs =
      ZarLabIndustryProfilePrefs();
  ZarBusinessActivity _labIndustryActivity = ZarBusinessActivity.mixed;
  ZarAccountingSqlite? _accountingDb;
  ZarPersistentAccountingRepository? _accountingRepo;
  ZarCanonicalLiveWriter? _liveWriter;
  ZarQuickAddCanonicalBridge? _quickAddBridge;
  ZarFinancialCommands? _financialCommands;
  /// Home cash hero mirrors the till selected on the cashbox screen (not the
  /// aggregate of every till).
  String _homeActiveCashboxId = zarDefaultCashboxId;
  final ZarHomeLayoutPrefs _homeLayoutPrefs = ZarHomeLayoutPrefs();
  ZarHomeLayout? _homeLayout;
  ZarAccountingUiMode _uiMode = ZarAccountingUiMode.simple;
  Map<String, String> _actorEmails = const {};
  bool _actorIsOwner = false;
  /// Trusted role from membership list (`owner`/`member`) or null if revoked.
  String? _actorMembershipRole;
  int _index = 0;
  final ValueNotifier<int> _cashboxTab = ValueNotifier<int>(0);
  bool _ready = false;
  bool _writing = false;
  Object? _loadError;
  Jalali _calendarSelectedDate = Jalali.now();

  /// Obligation records the user has already seen through the notification
  /// center or a direct record open. The bell badge counts only unseen open
  /// obligations, so it clears on review and re-arms for genuinely new items.
  final Set<String> _seenNotificationRecordIds = <String>{};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _notificationPreferences =
        ZarNativeNotificationRuntime.instance.preferences;
    unawaited(_load());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _epochWatcher?.dispose();
    ZarNativeNotificationRuntime.instance.setRecordTapHandler(null);
    // Injected shared DB is owned by main/cloud entry — do not close it here.
    if (widget.accountingDb == null) {
      _accountingDb?.close();
    }
    super.dispose();
  }

  /// Financial posting requires workspace ownership (or lab local-user).
  /// Membership alone / non-empty userId is never sufficient. Revoked owner
  /// status is re-read from membership snapshot — not cached indefinitely.
  bool get _mayAuthorizeFinancialPosting {
    // Local-first / preview (no cloud account): device acts as owner.
    if (widget.account == null) return true;
    final id = widget.account?.userId?.trim();
    if (id == null || id.isEmpty) return false;
    // Cloud: only workspace owner may post until finer role grants land.
    return _actorIsOwner;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(_epochWatcher?.checkNow());
    }
  }

  List<AppRecord> get records => _store.records;

  List<AppRecord> get openObligations => records
      .where(
        (record) =>
            record.type == RecordType.settlement &&
            record.status == SettlementStatus.open,
      )
      .toList(growable: false);

  /// History is the complete operational record, including open obligations.
  /// The open state remains a Settlement lifecycle state; it is not promoted
  /// into a Deal or treated as completed activity.
  List<AppRecord> get historyRecords => records.toList(growable: false);

  String get _actorId {
    final id = widget.account?.userId?.trim();
    if (id != null && id.isNotEmpty) return id;
    return 'local-user';
  }

  /// Runs without a full accounting bootstrap so ops decode cannot see null
  /// currency minor units that foundation already knows from event payloads.
  void _repairOpsCurrencyMinorUnitsEarly() {
    if (!ZarAccountingFeatureFlags.foundationEnabled) return;
    final db = widget.accountingDb ?? _accountingDb;
    if (db == null) return;
    ZarPersistentAccountingRepository(
      db: db,
      workspaceId: widget.businessId,
    ).repairOpsCurrencyMinorUnits();
  }

  /// Boots Accounting Core when foundation lab/cutover flag is on.
  /// Callsites: [_load], tests that enable [ZarAccountingFeatureFlags].
  void _ensureAccountingCoreReady() {
    if (!ZarAccountingFeatureFlags.foundationEnabled) {
      _quickAddBridge = null;
      _liveWriter = null;
      _financialCommands = null;
      return;
    }
    ZarAccountingFeatureFlags.assertWriterConfigurationLegal();
    // Never reuse a previous workspace's in-memory accounting repository.
    if (_accountingRepo != null &&
        _accountingRepo!.workspaceId != widget.businessId) {
      _accountingRepo = null;
      _liveWriter = null;
      _quickAddBridge = null;
      _financialCommands = null;
    }
    if (_accountingRepo != null && _accountingRepo!.isReady) {
      if (_mayAuthorizeFinancialPosting) {
        _accountingRepo!.memoryStore.grantFinancialPosting(_actorId);
        _accountingRepo!.memoryStore.memberUserIds.add(_actorId);
      }
      _liveWriter ??= ZarCanonicalLiveWriter(_accountingRepo!);
      _quickAddBridge ??= ZarQuickAddCanonicalBridge(_liveWriter!);
      _financialCommands ??= ZarFinancialCommands(
        writer: _liveWriter!,
        quickAdd: _quickAddBridge!,
        industryAuthority: _localIndustryTradingAuthority(),
        coinCatalog: _coinCatalogAuthority(),
      );
      _bindAccountingSnapshotHydrate();
      return;
    }
    final injected = widget.accountingDb;
    if (injected != null) {
      _accountingDb = injected;
    } else {
      // memory() only for isolated unit/widget fixtures without a shared DB.
      _accountingDb = ZarAccountingSqlite.memory();
    }
    final cashIds = _store.cashboxes.map((c) => c.id).toList(growable: false);
    final ids = cashIds.isEmpty ? <String>['main'] : cashIds;
    _accountingRepo = ZarPersistentAccountingRepository(
      db: _accountingDb!,
      workspaceId: widget.businessId,
    );
    _accountingRepo!.bootstrap(
      cashboxIds: ids,
      actorId: _actorId,
      authorizeActorToPost: _mayAuthorizeFinancialPosting,
    );
    _liveWriter = ZarCanonicalLiveWriter(_accountingRepo!);
    _quickAddBridge = ZarQuickAddCanonicalBridge(_liveWriter!);
    _financialCommands = ZarFinancialCommands(
      writer: _liveWriter!,
      quickAdd: _quickAddBridge!,
      industryAuthority: _localIndustryTradingAuthority(),
      coinCatalog: _coinCatalogAuthority(),
    );
    _bindAccountingSnapshotHydrate();
  }

  ZarCoinCatalogAuthority _coinCatalogAuthority() =>
      ZarLiveCoinCatalogAuthority(
        workspaceId: widget.businessId,
        loadTypes: () => _store.coinTypes,
      );

  ZarLocalIndustryTradingAuthority? _localIndustryTradingAuthority() {
    final db = _accountingDb;
    if (db == null) return null;
    final conf = ZarSqliteIndustryConfigurationRepository(db);
    return ZarLocalIndustryTradingAuthority(
      loadCapabilities: conf.loadWorkspaceCapabilitiesSync,
    );
  }

  bool get _financialAuthorityUnavailable =>
      ZarFinancialAuthority.fromFlags(
        canonicalReady: _accountingRepo != null && _accountingRepo!.isReady,
      ) ==
      ZarFinancialAuthorityKind.unavailable;

  /// Authority unavailable **or** application permission denial.
  bool get _financialPresentationBlocked {
    if (_financialAuthorityUnavailable) return true;
    final gate = ZarFinancialPermissionGate.requireAccess(
      permissions: _resolveFinancialPermissions(),
      workspaceId: widget.businessId,
      actorId: _actorId,
      repositoryWorkspaceId: _accountingRepo?.workspaceId,
    );
    return !gate.allowed;
  }

  /// Authority-aware person balance read — never substitutes empty/zero for
  /// unavailable (that looks settled).
  ZarPersonBalanceRead _personBalanceRead(String personId) =>
      const ZarFinancialQueries().projectPersonBalance(
        foundationEnabled: ZarAccountingFeatureFlags.foundationEnabled,
        accountingRepo: _accountingRepo,
        personId: personId,
        legacyBalanceFor: _store.balanceFor,
        permissions: _resolveFinancialPermissions(),
        workspaceId: widget.businessId,
        actorId: _actorId,
      );

  /// Legacy-compatible balance accessor for screens that still take a balance
  /// object. Callers must also check [_financialAuthorityUnavailable].
  ZarCustomerOperationalBalance? _personBalanceOrNull(String personId) {
    final read = _personBalanceRead(personId);
    if (read.isUnavailable) return null;
    return read.value;
  }

  /// Returns balance only when authority can supply one. Never invents empty
  /// buckets for unavailable — callers must treat null + unavailable flag.
  ZarCustomerOperationalBalance? _personBalanceFor(String personId) =>
      _personBalanceOrNull(personId);

  void _bindAccountingSnapshotHydrate() {
    final repo = widget.repository;
    if (repo is! ZarCloudOfflineRepository) return;
    repo.onAccountingSnapshotApplied = () {
      final accounting = _accountingRepo;
      if (accounting == null || !accounting.isReady) return;
      accounting.rehydrateFromSqlite();
      if (!mounted) return;
      setState(() {});
    };
  }

  Future<void> _load() async {
    try {
      try {
        // Secure storage can hang under widget tests (no platform channel).
        _bridge.deviceRef = await _deviceAttribution
            .current()
            .timeout(const Duration(milliseconds: 250));
      } catch (_) {
        // Attribution is best-effort; writes still succeed without a stamp.
      }
      // Backfill incomplete currency deal rows BEFORE ops snapshot decode.
      _repairOpsCurrencyMinorUnitsEarly();
      await _store.refresh();
      if (!mounted) return;
      _ensureAccountingCoreReady();
      // SharedPreferences has no platform channel under plain widget tests and
      // can hang forever — same trap as secure storage above. Fall back to the
      // catalog default so the shell can paint.
      var activeTill = zarInitialCashboxSelection(_store.cashboxes);
      try {
        activeTill = await _activeCashboxPrefs
            .resolve(widget.businessId, _store.cashboxes)
            .timeout(const Duration(milliseconds: 250));
      } catch (_) {
        // Keep catalog default; prefs remain best-effort for device runs.
      }
      ZarHomeLayout? homeLayout;
      try {
        homeLayout = await _homeLayoutPrefs
            .read(
              userId: _actorId,
              workspaceId: widget.businessId,
              activities: _activeActivities(),
              permissions: _resolveFinancialPermissions(),
            )
            .timeout(const Duration(milliseconds: 250));
      } catch (_) {
        homeLayout = null;
      }
      var uiMode = ZarAccountingUiMode.simple;
      try {
        uiMode = await ZarAccountingModePrefs()
            .read(_actorId)
            .timeout(const Duration(milliseconds: 250));
      } catch (_) {
        uiMode = ZarAccountingUiMode.simple;
      }
      var labIndustry = ZarBusinessActivity.mixed;
      if (ZarAccountingFeatureFlags.foundationEnabled) {
        try {
          labIndustry = await _labIndustryPrefs
                  .read(widget.businessId)
                  .timeout(const Duration(milliseconds: 250)) ??
              ZarBusinessActivity.mixed;
        } catch (_) {
          labIndustry = ZarBusinessActivity.mixed;
        }
      }
      if (!mounted) return;
      setState(() {
        _ready = true;
        _loadError = null;
        _homeActiveCashboxId = activeTill;
        _homeLayout = homeLayout;
        _uiMode = uiMode;
        _labIndustryActivity = labIndustry;
      });
      unawaited(_syncActiveShopNameFromMembership());
      unawaited(_refreshActorEmails());
      _startEpochWatcher();
      unawaited(_runAutoBackup());
      ZarNativeNotificationRuntime.instance.setRecordTapHandler(
        _handleNativeRecordTap,
      );
      try {
        await _persistedReminders.reconcileAll(records);
      } catch (_) {
        // Business data is already loaded. Native delivery can be repaired from
        // the persisted reminder plans later without blocking app access.
      }
    } catch (error) {
      if (mounted) setState(() => _loadError = error);
    }
  }

  Future<void> _syncActiveShopNameFromMembership() async {
    final client = widget.workspaceMembership;
    if (client == null) return;
    try {
      final rows = await client.listMyWorkspaces().timeout(
        const Duration(seconds: 8),
      );
      ZarWorkspaceSummary? active;
      for (final row in rows) {
        if (row.isActive) {
          active = row;
          break;
        }
      }
      final name = (active?.displayName ?? '').trim();
      if (name.isEmpty || !mounted) return;
      _store.setWorkspaceDisplayName(name);
      if (mounted) setState(() {});
    } catch (_) {
      // Shop title is best-effort; snapshot/rename paths still apply.
    }
  }

  Future<void> _refreshActorEmails() async {
    final client = widget.workspaceMembership;
    if (client == null) return;
    try {
      final snap = await client.listMembers().timeout(
        const Duration(seconds: 8),
      );
      if (!mounted) return;
      final next = <String, String>{
        for (final member in snap.members)
          if (_actorLabelForMember(member) != null)
            member.userId: _actorLabelForMember(member)!,
      };
      String? myRole;
      for (final member in snap.members) {
        if (member.userId == _actorId) {
          myRole = member.role;
          break;
        }
      }
      if (snap.actorIsOwner) {
        myRole = 'owner';
      }
      setState(() {
        _actorEmails = next;
        _actorIsOwner = snap.actorIsOwner;
        _actorMembershipRole = myRole;
      });
      // Revoke cached financial posting if ownership was removed.
      final repo = _accountingRepo;
      if (repo != null && repo.isReady) {
        repo.clearSessionAuthorization();
        if (_mayAuthorizeFinancialPosting) {
          repo.memoryStore.grantFinancialPosting(_actorId);
          repo.memoryStore.memberUserIds.add(_actorId);
        }
      }
    } catch (_) {
      // Label resolution is best-effort; UI falls back to truncated user id.
    }
  }

  static String? _actorLabelForMember(ZarWorkspaceMemberRow member) {
    final name = (member.displayName ?? '').trim();
    if (name.isNotEmpty) return name;
    final email = (member.email ?? '').trim();
    if (email.isNotEmpty) return email;
    return null;
  }

  void _startEpochWatcher() {
    final repository = widget.repository;
    if (repository is! ZarWorkspaceEpochSource) return;
    final source = repository as ZarWorkspaceEpochSource;
    _epochWatcher?.dispose();
    _epochWatcher = ZarWorkspaceEpochWatcher(
      source: source,
      pushSignals: source.openRemoteChangeSignals(),
      isPaused: () => !_ready || _writing || !mounted,
      onRemoteChange: _onRemoteEpochChange,
    )..start();
  }

  Future<void> _onRemoteEpochChange() async {
    if (!mounted || _writing) return;
    try {
      await _refreshFromServer();
      unawaited(_refreshActorEmails());
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('اطلاعات از سرور تازه شد (تغییر از دستگاه دیگر).'),
          duration: Duration(seconds: 4),
        ),
      );
    } on ZarMembershipRevokedException catch (error) {
      await _handleMembershipRevoked(error);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('تازه‌سازی ناموفق بود. اتصال را بررسی کنید.'),
          duration: Duration(seconds: 4),
        ),
      );
    }
  }

  Future<void> _handleMembershipRevoked(
    ZarMembershipRevokedException error,
  ) async {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(error.message),
        duration: const Duration(seconds: 6),
      ),
    );
    final signOut = widget.account?.onSignOut;
    if (signOut != null) {
      await signOut();
    }
  }

  /// Silent rolling local backup. A business losing its phone must not lose
  /// its books, so every successful startup refreshes the rolling history in
  /// the app documents directory. Backup problems are never surfaced as app
  /// errors — the manual backup screen remains the explicit user path.
  Future<void> _runAutoBackup() async {
    try {
      final docs = await getApplicationDocumentsDirectory();
      final coordinator = ZarAutoBackupCoordinator(
        backupManager: _backupManager,
        directory: Directory(
          '${docs.path}${Platform.pathSeparator}auto-backups',
        ),
        onError: (_) {},
      );
      await coordinator.runIfNeeded();
    } catch (_) {
      // Auto backup is best-effort by design.
    }
  }

  void _handleNativeRecordTap(String recordId) {
    if (!mounted) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_ready) return;
      final record = _store.recordById(recordId);
      if (record == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('این یادآوری دیگر در دسترس نیست.')),
        );
        return;
      }
      setState(() => _seenNotificationRecordIds.add(recordId));
      unawaited(_openRecord(record));
    });
  }

  Future<bool> _runWrite(Future<void> Function() action) async {
    if (_writing) return false;
    setState(() => _writing = true);
    final result = await _writes.run(action);
    if (!mounted) return result.succeeded;
    setState(() => _writing = false);

    if (result.succeeded) {
      setState(() {});
      return true;
    }

    final conflict = result.error;
    if (conflict is ZarMembershipRevokedException) {
      await _handleMembershipRevoked(conflict);
      return false;
    }
    final message = conflict is ZarCloudWriteConflictException
        ? conflict.message
        : 'اطلاعات ثبت نشد. دوباره تلاش کنید.';
    final SnackBarAction? snackAction;
    if (result.canRetry) {
      snackAction = SnackBarAction(
        label: 'تلاش دوباره',
        onPressed: () => unawaited(_retryLastWrite()),
      );
    } else if (conflict is ZarCloudWriteConflictException &&
        conflict.needsReload) {
      snackAction = SnackBarAction(
        label: 'تازه‌سازی',
        onPressed: () => unawaited(_reloadAfterConflict()),
      );
    } else {
      snackAction = null;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        duration: const Duration(seconds: 6),
        action: snackAction,
      ),
    );
    return false;
  }

  Future<void> _refreshFromServer() async {
    try {
      await _store.refresh();
      try {
        await _persistedReminders.reconcileAll(records);
      } catch (_) {}
      if (mounted) setState(() {});
    } on ZarMembershipRevokedException catch (error) {
      await _handleMembershipRevoked(error);
      rethrow;
    }
  }

  Future<void> _reloadAfterConflict() async {
    if (!mounted || _writing) return;
    setState(() => _writing = true);
    try {
      await _refreshFromServer();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('اطلاعات از سرور تازه شد. دوباره ثبت کنید.'),
          duration: Duration(seconds: 4),
        ),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('تازه‌سازی ناموفق بود. اتصال را بررسی کنید.'),
          duration: Duration(seconds: 4),
        ),
      );
    } finally {
      if (mounted) setState(() => _writing = false);
    }
  }

  Future<bool> _retryLastWrite() async {
    if (_writing || !_writes.hasRetryableFailure) return false;
    setState(() => _writing = true);
    final result = await _writes.retryLastFailure();
    if (!mounted) return result.succeeded;
    setState(() => _writing = false);

    if (result.succeeded) {
      setState(() {});
      try {
        await _persistedReminders.reconcileAll(records);
      } catch (_) {}
      if (!mounted) return result.succeeded;
    }

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          result.succeeded
              ? 'اطلاعات با موفقیت ثبت شد.'
              : 'ثبت اطلاعات دوباره ناموفق بود.',
        ),
        action: !result.succeeded && result.canRetry
            ? SnackBarAction(
                label: 'تلاش دوباره',
                onPressed: () => unawaited(_retryLastWrite()),
              )
            : null,
      ),
    );
    return result.succeeded;
  }

  Future<void> _savePersonOrThrow(AppPerson person) async {
    if (_writing) throw StateError('Write already in progress.');
    setState(() => _writing = true);
    try {
      await _store.savePerson(person);
      if (mounted) setState(() {});
    } finally {
      if (mounted) setState(() => _writing = false);
    }
  }

  Future<void> _exportPeopleListCsv() async {
    try {
      final stamp = DateTime.now()
          .toIso8601String()
          .replaceAll(':', '')
          .replaceAll('.', '')
          .replaceAll('-', '');
      final csv = _backupManager.createPeopleListCsv();
      await const PlatformBackupFileService().shareCsv(
        fileName: 'people-list-$stamp.csv',
        contents: csv,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('فهرست اشخاص برای اشتراک‌گذاری آماده شد.'),
        ),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('خروجی فهرست اشخاص انجام نشد.')),
      );
    }
  }

  Future<void> _importPersonFromContacts() async {
    try {
      final contact = await FlutterNativeContactPicker().selectPhoneNumber();
      if (!mounted || contact == null) return;
      final name = (contact.fullName ?? '').trim();
      final phoneNumbers = contact.phoneNumbers ?? const <String>[];
      final phone = (contact.selectedPhoneNumber ??
              (phoneNumbers.isEmpty ? '' : phoneNumbers.first))
          .trim();
      if (name.isEmpty && phone.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('مخاطب انتخاب‌شده اطلاعاتی نداشت.')),
        );
        return;
      }
      final duplicate = _store.activePeople.cast<AppPerson?>().firstWhere(
        (person) {
          final existingPhone = (person?.phone ?? '').trim();
          if (phone.isEmpty || existingPhone.isEmpty) return false;
          return phoneToEnglishDigits(existingPhone) ==
              phoneToEnglishDigits(phone);
        },
        orElse: () => null,
      );
      if (duplicate != null) {
        final merge = await showDialog<bool>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            title: const Text('شخص تکراری'),
            content: Text(
              'شخصی با شماره ${toPersianDigits(phone)} از قبل هست '
              '(${duplicate.name}). همان را باز کنیم؟',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, false),
                child: const Text('شخص جدید'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(dialogContext, true),
                child: const Text('باز کردن'),
              ),
            ],
          ),
        );
        if (!mounted) return;
        if (merge == true) {
          await Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => _buildPersonDetail(duplicate)),
          );
          return;
        }
      }
      await showModalBottomSheet<AppPerson>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        builder: (_) => ConfirmedPersonEditorSheet(
          initialName: name.isEmpty ? null : name,
          initialPhone: phone.isEmpty
              ? null
              : formatPersonPhoneDisplay(phone),
          onSave: _savePersonOrThrow,
          onReload: _refreshFromServer,
        ),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('ورود از مخاطبین در این دستگاه ممکن نشد.'),
        ),
      );
    }
  }

  Future<void> _saveRecordOrThrow(
    AppRecord record, {
    String action = 'edit',
  }) async {
    if (_writing) throw StateError('Write already in progress.');
    setState(() => _writing = true);
    try {
      await _store.saveRecord(record, auditAction: action);
      final persisted = _store.recordById(record.id);
      if (persisted != null) {
        try {
          await _persistedReminders.reconcileRecord(persisted);
        } catch (_) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text(
                  'اطلاعات ثبت شد، اما یادآوری دستگاه به‌روزرسانی نشد.',
                ),
              ),
            );
          }
        }
      }
      if (mounted) setState(() {});
    } finally {
      if (mounted) setState(() => _writing = false);
    }
  }

  ReminderPlan _quickAddReminderPlan(QuickAddDraft draft) {
    final customAt = draft.customReminderAt;
    if (customAt != null) {
      return ReminderPlan(
        rules: [
          ReminderRule.custom(
            id: zarNewId('quick-add-custom'),
            customAt: customAt.toLocal(),
          ),
        ],
      );
    }
    return reminderPlanFromLegacyLabel(draft.reminder);
  }

  Future<void> _saveQuickAddDraftOrThrow(
    QuickAddDraft draft, {
    ValueChanged<String>? onSaved,
  }) async {
    if (_writing) throw StateError('Write already in progress.');

    final isSettlement =
        draft.operation == 'دریافت' || draft.operation == 'تحویل';
    if (draft.asset == 'سکه') {
      if (!ZarAccountingFeatureFlags.foundationEnabled) {
        final coinId = await _saveCoinQuickAdd(
          draft,
          isSettlement: isSettlement,
        );
        onSaved?.call(coinId);
        return;
      }
      final coinId = await _saveCanonicalCoinQuickAdd(
        draft,
        isSettlement: isSettlement,
      );
      onSaved?.call(coinId);
      return;
    }
    final isCurrency = draft.asset == 'ارز' || draft.asset == 'وجه نقد';
    final isSilver = draft.asset == 'نقره';
    final isJewelry = draft.asset == 'جواهر';
    final isManufactured = draft.asset == 'طلای ساخته‌شده' ||
        draft.asset.startsWith('mgold:piece:') ||
        draft.asset.startsWith('mgold:sku:');
    final isWeightMetal =
        draft.asset == 'طلا' || isSilver || isManufactured;
    final currencyCode = draft.currencyCode;

    if (isCurrency && currencyCode == null) {
      throw const FormatException('نوع ارز را انتخاب کنید.');
    }
    final fxCurrencyCode = currencyCode ?? '';

    int? totalToman;
    String? tomanRate;
    if (!isSettlement) {
      if (isJewelry) {
        final agreed = (draft.totalToman ?? draft.tomanRate ?? '').trim();
        if (agreed.isEmpty) {
          throw const FormatException('مبلغ توافق‌شده جواهر الزامی است.');
        }
        tomanRate = normalizeDecimal(agreed);
        if (tomanRate.contains('.') &&
            RegExp(r'[1-9]').hasMatch(tomanRate.split('.').last)) {
          throw const FormatException(
            'مبلغ توافق‌شده جواهر باید تومان صحیح باشد.',
          );
        }
      } else if (draft.tomanRate == null) {
        throw const FormatException('نرخ یا مبلغ معامله را وارد کنید.');
      } else {
      tomanRate = normalizeDecimal(draft.tomanRate!);
      if (!isCurrency && tomanRate.contains('.')) {
        throw FormatException(
          isSilver
              ? 'قیمت نقره باید تومان صحیح باشد.'
              : 'قیمت طلا باید تومان صحیح باشد.',
        );
      }
      }
      if (isCurrency) {
        totalToman = ZarFxQuickAddConsideration.resolveAgreedToman(
          amount: draft.amount,
          tomanRate: tomanRate,
          totalToman: draft.totalToman,
        ).toInt();
      } else if (isSilver) {
        final preview = ZarSilverDealPricing.calculate(
          fineness: draft.goldFineness!,
          priceReferenceFineness:
              draft.goldPriceReferenceFineness ?? draft.goldFineness!,
          inputWeight: draft.amount,
          inputWeightUnit: ZarGoldUnit.values.byName(
            draft.goldInputUnit ?? ZarGoldUnit.gram.name,
          ),
          priceUnit: ZarGoldUnit.values.byName(
            draft.goldPriceUnit ?? ZarGoldUnit.gram.name,
          ),
          pricePerUnitToman: ZarTomanAmount(int.parse(tomanRate)),
        ).totalToman.wholeTomans;
        totalToman = ZarSilverQuickAddSubmission.postedTradeToman(
          agreedTotalToman: draft.totalToman,
          previewFallback: BigInt.from(preview),
        ).toInt();
      } else if (isJewelry) {
        final preview = draft.tomanRate == null
            ? BigInt.zero
            : BigInt.parse(normalizeDecimal(draft.tomanRate!).split('.').first);
        totalToman = ZarJewelryQuickAddSubmission.postedTradeToman(
          agreedTotalToman: draft.totalToman ?? draft.tomanRate,
          previewFallback: preview,
        ).toInt();
      } else if (isManufactured) {
        // Manufactured unique-piece Quick Add uses sealed consideration
        // (tomanRate / totalToman) — not melted gold rate×weight pricing.
        if (draft.totalToman != null && draft.totalToman!.trim().isNotEmpty) {
          totalToman = int.parse(
            normalizeDecimal(draft.totalToman!).split('.').first,
          );
        } else {
          totalToman = int.parse(normalizeDecimal(tomanRate).split('.').first);
        }
      } else {
        // Melted gold: preview is informational. An explicit agreed total
        // (draft.totalToman) is the posted consideration (Q7).
        if (draft.totalToman != null && draft.totalToman!.trim().isNotEmpty) {
          totalToman = int.parse(
            normalizeDecimal(draft.totalToman!).split('.').first,
          );
        } else {
          totalToman = ZarGoldDealPricing.calculate(
            fineness: draft.goldFineness!,
            priceReferenceFineness:
                draft.goldPriceReferenceFineness ?? draft.goldFineness!,
            inputWeight: draft.amount,
            inputWeightUnit: ZarGoldUnit.values.byName(
              draft.goldInputUnit ?? ZarGoldUnit.gram.name,
            ),
            priceUnit: ZarGoldUnit.values.byName(
              draft.goldPriceUnit ?? ZarGoldUnit.gram.name,
            ),
            pricePerUnitToman: ZarTomanAmount(int.parse(tomanRate)),
          ).totalToman.wholeTomans;
        }
      }
    }

    final amountDisplay = isCurrency
        ? ZarAmountFormatter.currency(
            ZarAmountParser.currency(
              draft.amount,
              code: currencyCode!,
              minorUnitScale: ZarFxQuickAddConsideration.trustedMinorUnitScale(
                fxCurrencyCode,
              ),
            ),
          )
        : toPersianDigits(ZarAmountParser.gold(draft.amount).decimal);
    final transactionTime =
        draft.time ?? TimeOfDay.fromDateTime(DateTime.now());

    final record = AppRecord(
      id: (draft.operationIdentity != null &&
              draft.operationIdentity!.trim().isNotEmpty)
          ? draft.operationIdentity!.trim()
          : zarNewId('n'),
      type: isSettlement ? RecordType.settlement : RecordType.deal,
      operationLabel: draft.operation,
      personId: draft.personId,
      amountDisplay: amountDisplay,
      assetLabel: draft.asset == 'وجه نقد'
          ? 'وجه نقد'
          : isCurrency
          ? 'ارز'
          : isManufactured
          ? 'طلای ساخته‌شده'
          : isSilver
          ? 'گرم نقره'
          : 'گرم طلا',
      currencyCode: currencyCode,
      date: draft.date,
      time: transactionTime,
      note: draft.note.isEmpty ? null : draft.note,
      goldFineness: isWeightMetal ? draft.goldFineness : null,
      goldPriceReferenceFineness: isWeightMetal
          ? draft.goldPriceReferenceFineness
          : null,
      goldInputWeight: isWeightMetal ? normalizeDecimal(draft.amount) : null,
      goldInputUnit: isWeightMetal
          ? (draft.goldInputUnit ?? ZarGoldUnit.gram.name)
          : null,
      goldPriceUnit: !isSettlement && isWeightMetal
          ? (draft.goldPriceUnit ?? ZarGoldUnit.gram.name)
          : null,
      tomanRate: tomanRate,
      totalToman: totalToman,
      cashboxId: zarRecordSupportsCashboxAttribution(assetLabel: draft.asset)
          ? draft.cashboxId
          : null,
    );
    final runtimePlan = isSettlement
        ? _quickAddReminderPlan(draft)
        : const ReminderPlan();

    setState(() => _writing = true);
    try {
      // Canonical accounting first. Never persist a presentation document if
      // the financial writer rejects the economic command.
      if (ZarAccountingFeatureFlags.foundationEnabled) {
        _ensureAccountingCoreReady();
        final cmds = _financialCommands;
        if (cmds == null) {
          throw const FormatException(
            'Accounting Core برای Quick Add آماده نیست.',
          );
        }
        final total = totalToman != null
            ? BigInt.from(totalToman)
            : (draft.totalToman == null
                  ? null
                  : BigInt.parse(draft.totalToman!));
        BigInt settled = BigInt.zero;
        if (draft.settledToman != null && draft.settledToman!.trim().isNotEmpty) {
          final settledRaw = normalizeDecimal(draft.settledToman!);
          if (isSilver &&
              settledRaw.contains('.') &&
              RegExp(r'[1-9]').hasMatch(settledRaw.split('.').last)) {
            throw const FormatException(
              'مبلغ تسویه نقره باید تومان صحیح باشد.',
            );
          }
          if (isJewelry &&
              settledRaw.contains('.') &&
              RegExp(r'[1-9]').hasMatch(settledRaw.split('.').last)) {
            throw const FormatException(
              'ارزش اختیاری جواهر باید تومان صحیح باشد.',
            );
          }
          settled = BigInt.parse(settledRaw.split('.').first);
        }
        final inputUnit = ZarGoldUnit.values.byName(
          draft.goldInputUnit ?? ZarGoldUnit.gram.name,
        );
        var qtyCanonical = normalizeDecimal(draft.amount);
        var deliveredCanonical = (draft.deliveredQuantity ?? '').trim();
        if (isWeightMetal) {
          qtyCanonical = zarGoldWeightInGrams(qtyCanonical, inputUnit);
          if (deliveredCanonical.isNotEmpty) {
            deliveredCanonical =
                zarGoldWeightInGrams(deliveredCanonical, inputUnit);
          }
        }
        final g = draft.date.toGregorian();
        final t = draft.time;
        final effectiveAt = t == null
            ? DateTime.utc(g.year, g.month, g.day, 12)
            : DateTime(g.year, g.month, g.day, t.hour, t.minute).toUtc();
        final nowMicros = DateTime.now().toUtc().microsecondsSinceEpoch;
        final dealAtMicros = effectiveAt.microsecondsSinceEpoch;
        if (_financialPresentationBlocked) {
          throw const FormatException(
            'منبع مالی ناموجود یا دسترسی مجاز نیست؛ Quick Add متوقف شد.',
          );
        }
        String? pricingSnapshotId;
        String? meltedLotId;
        ZarMeltedQuotationEnvelope? acceptedQuotation;
        ZarMeltedQuickAddPlan? meltedPlan;
        var assetLabelForPost = draft.asset;
        String? goldFinenessForPost = draft.goldFineness;
        if (isManufactured) {
          ZarAssetIdentity mfgAsset;
          try {
            mfgAsset = ZarQuickAddCanonicalBridge.assetFromDraft(
              assetLabel: draft.asset,
              currencyCode: currencyCode,
              goldFineness: draft.goldFineness ?? draft.manufacturedPieceId,
            );
          } on FormatException catch (e) {
            throw FormatException(e.message);
          }
          assetLabelForPost = mfgAsset.key;
          goldFinenessForPost = mfgAsset.manufacturedId;
          final perms = _resolveFinancialPermissions();
          pricingSnapshotId =
              ZarManufacturedQuickAddSubmission.requireConfirmedSnapshotId(
            db: _accountingRepo!.db,
            workspaceId: widget.businessId,
            identityKey: mfgAsset.key,
            actorId: _actorId,
            permissions: perms,
            postedAmountToman: total ?? BigInt.zero,
            confirmedSnapshotId: draft.manufacturedPricingSnapshotId,
            confirmedWorkspaceId: draft.manufacturedWorkspaceId,
            confirmedIdentityKey: draft.manufacturedIdentityKey,
            confirmedFingerprint: draft.manufacturedSnapshotFingerprint,
            confirmedAgreedToman: draft.manufacturedAgreedConsiderationToman,
          );
        }
        if (draft.operation == 'خرید' || draft.operation == 'فروش') {
          meltedPlan = const ZarMeltedQuickAddSubmission().plan(
            accountingRepo: _accountingRepo!,
            permissions: _resolveFinancialPermissions(),
            workspaceId: widget.businessId,
            actorId: _actorId,
            opsDocumentId: record.id,
            operation: draft.operation,
            assetLabel: draft.asset,
            currencyCode: currencyCode,
            goldFineness: goldFinenessForPost,
            quantityGrams: qtyCanonical,
            deliveredQuantityGrams: deliveredCanonical,
            totalToman: total,
            cashboxId: draft.cashboxId,
            effectiveAt: effectiveAt,
            tomanRate: tomanRate,
            goldPriceReferenceFineness: draft.goldPriceReferenceFineness,
            goldPriceUnit: draft.goldPriceUnit,
            explicitSaleLotId: draft.meltedLotId,
            negotiationNote: draft.note,
          );
          if (meltedPlan.isMelted) {
            meltedLotId = meltedPlan.meltedLotId;
            acceptedQuotation = meltedPlan.acceptedQuotation;
          }
        }
        void writeQuickAddOps() {
            // Same SQLite txn as accounting+outbox (unified local DB).
            if (isSettlement) {
              final scheduled = DateTime(
                draft.date.year,
                draft.date.month,
                draft.date.day,
                transactionTime.hour,
                transactionTime.minute,
              ).toUtc();
              _accountingRepo!.insertOpsSettlementRaw(
                id: record.id,
                businessId: widget.businessId,
                personId: draft.personId,
                direction:
                    draft.operation == 'دریافت' ? 'receive' : 'deliver',
                assetType: isCurrency
                    ? 'currency'
                    : isManufactured
                        ? 'manufacturedGold'
                        : (isSilver ? 'silver' : 'gold'),
                goldDecimal: isWeightMetal ? qtyCanonical : null,
                goldUnit: isWeightMetal ? 'gram' : null,
                goldPurity: isManufactured
                    ? (goldFinenessForPost ?? draft.goldFineness)
                    : (isWeightMetal ? draft.goldFineness : null),
                currencyCode: isCurrency ? currencyCode : null,
                currencyMinorUnits: isCurrency
                    ? ZarAmountParser.currency(
                        draft.amount,
                        code: currencyCode!,
                        minorUnitScale:
                            ZarFxQuickAddConsideration.trustedMinorUnitScale(
                          fxCurrencyCode,
                        ),
                      ).minorUnits
                    : null,
                currencyMinorUnitScale: isCurrency
                    ? ZarFxQuickAddConsideration.trustedMinorUnitScale(
                        fxCurrencyCode,
                      )
                    : null,
                scheduledAtMicros: scheduled.microsecondsSinceEpoch,
                hasTime: true,
                status: 'open',
                note: draft.note.isEmpty ? null : draft.note,
                createdBy: _actorId,
                createdAtMicros: nowMicros,
                updatedAtMicros: nowMicros,
                cashboxId: draft.cashboxId,
              );
              return;
            }
            _accountingRepo!.insertOpsDealRaw(
              id: record.id,
              businessId: widget.businessId,
              type: draft.operation == 'فروش' ? 'sell' : 'buy',
              personId: draft.personId,
              assetType: isCurrency
                  ? 'currency'
                  : isManufactured
                      ? 'manufacturedGold'
                      : (isSilver ? 'silver' : 'gold'),
              goldDecimal: isWeightMetal ? qtyCanonical : null,
              goldUnit: isWeightMetal ? 'gram' : null,
              goldPurity: isManufactured
                  ? (goldFinenessForPost ?? draft.goldFineness)
                  : (isWeightMetal ? draft.goldFineness : null),
              currencyCode: isCurrency ? currencyCode : null,
              currencyMinorUnits: isCurrency
                  ? ZarAmountParser.currency(
                      draft.amount,
                      code: currencyCode!,
                      minorUnitScale:
                          ZarFxQuickAddConsideration.trustedMinorUnitScale(
                        fxCurrencyCode,
                      ),
                    ).minorUnits
                  : null,
              currencyMinorUnitScale: isCurrency
                  ? ZarFxQuickAddConsideration.trustedMinorUnitScale(
                      fxCurrencyCode,
                    )
                  : null,
              pricingKind: isCurrency
                  ? 'currency'
                  : isManufactured
                      ? 'manufacturedGold'
                      : (isSilver ? 'silver' : 'gold'),
              goldFinenessDecimal: isManufactured
                  ? (goldFinenessForPost ?? draft.goldFineness)
                  : (isWeightMetal ? draft.goldFineness : null),
              goldPriceReferenceFineness: isManufactured
                  ? null
                  : (isWeightMetal ? draft.goldPriceReferenceFineness : null),
              goldInputDecimal: isWeightMetal ? qtyCanonical : null,
              goldInputUnit: isWeightMetal ? 'gram' : null,
              tomanRateDecimal: draft.tomanRate,
              totalToman: totalToman,
              dealAtMicros: dealAtMicros,
              status: 'active',
              note: draft.note.isEmpty ? null : draft.note,
              createdBy: _actorId,
              createdAtMicros: nowMicros,
              updatedAtMicros: nowMicros,
              cashboxId: draft.cashboxId,
            );
        }
        final silverConfirmed =
            draft.silverFinenessConfirmed &&
            normalizeDecimal(draft.silverConfirmedFineness ?? '') ==
                normalizeDecimal(draft.goldFineness ?? '');
        final posted = (draft.asset == 'ارز' &&
                (draft.operation == 'خرید' || draft.operation == 'فروش'))
            ? const ZarFxQuickAddSubmission().submit(
                cmds: cmds,
                permissions: _resolveFinancialPermissions(),
                workspaceId: widget.businessId,
                opsDocumentId: record.id,
                operation: draft.operation,
                assetLabel: assetLabelForPost,
                personId: draft.personId,
                amount: qtyCanonical,
                currencyCode: fxCurrencyCode,
                tomanRate: tomanRate ?? '',
                agreedTotalToman: draft.totalToman,
                cashboxId: draft.cashboxId,
                actorId: _actorId,
                effectiveAt: effectiveAt,
                deliveredQuantity: deliveredCanonical,
                settledToman: settled,
                opsWriter: writeQuickAddOps,
              )
            : (isJewelry &&
                  (draft.operation == 'خرید' || draft.operation == 'فروش'))
            ? const ZarJewelryQuickAddSubmission().submitPostedTrade(
                cmds: cmds,
                permissions: _resolveFinancialPermissions(),
                workspaceId: widget.businessId,
                opsDocumentId: record.id,
                operation: draft.operation,
                personId: draft.personId,
                pieceId: draft.jewelryPieceId ?? draft.goldFineness ?? '',
                metalNetGrams: draft.jewelryMetalNetGrams ?? '',
                stoneCarats: draft.jewelryStoneCarats ?? '',
                metalFineness: draft.jewelryMetalFineness ?? '',
                agreedTotalToman: draft.totalToman,
                previewFallback: total ?? BigInt.zero,
                cashboxId: draft.cashboxId,
                actorId: _actorId,
                effectiveAt: effectiveAt,
                serial: draft.jewelrySerial,
                certificate: draft.jewelryCertificate,
                sku: draft.jewelrySku,
                deliveredQuantity: deliveredCanonical,
                settledToman: settled,
                custody: draft.jewelryCustody,
                opsWriter: writeQuickAddOps,
              )
            : (isJewelry &&
                  (draft.operation == 'دریافت' || draft.operation == 'تحویل'))
            ? const ZarJewelryQuickAddSubmission().submitNativeSettlement(
                cmds: cmds,
                permissions: _resolveFinancialPermissions(),
                workspaceId: widget.businessId,
                opsDocumentId: record.id,
                operation: draft.operation,
                personId: draft.personId,
                pieceId: draft.jewelryPieceId ?? draft.goldFineness ?? '',
                metalNetGrams: draft.jewelryMetalNetGrams ?? '',
                stoneCarats: draft.jewelryStoneCarats ?? '',
                metalFineness: draft.jewelryMetalFineness ?? '',
                cashboxId: draft.cashboxId,
                actorId: _actorId,
                effectiveAt: effectiveAt,
                settledToman:
                    (draft.settledToman == null ||
                        draft.settledToman!.trim().isEmpty)
                    ? null
                    : settled,
                custody: draft.jewelryCustody,
                serial: draft.jewelrySerial,
                certificate: draft.jewelryCertificate,
                opsWriter: writeQuickAddOps,
              )
            : (isSilver &&
                  (draft.operation == 'خرید' || draft.operation == 'فروش'))
            ? const ZarSilverQuickAddSubmission().submitPostedTrade(
                cmds: cmds,
                permissions: _resolveFinancialPermissions(),
                workspaceId: widget.businessId,
                opsDocumentId: record.id,
                operation: draft.operation,
                personId: draft.personId,
                quantityGrams: qtyCanonical,
                fineness: draft.goldFineness ?? '',
                silverFinenessConfirmed: silverConfirmed,
                silverConfirmedFineness: draft.silverConfirmedFineness,
                agreedTotalToman: draft.totalToman,
                previewFallback: total ?? BigInt.zero,
                cashboxId: draft.cashboxId,
                actorId: _actorId,
                effectiveAt: effectiveAt,
                deliveredQuantity: deliveredCanonical,
                settledToman: settled,
                opsWriter: writeQuickAddOps,
              )
            : (isManufactured &&
                  (draft.operation == 'خرید' || draft.operation == 'فروش'))
            ? const ZarManufacturedQuickAddSubmission().submit(
                cmds: cmds,
                db: _accountingRepo!.db,
                permissions: _resolveFinancialPermissions(),
                workspaceId: widget.businessId,
                opsDocumentId: record.id,
                operation: draft.operation,
                assetLabel: draft.asset,
                personId: draft.personId,
                amount: qtyCanonical,
                goldFineness: goldFinenessForPost,
                totalToman: draft.totalToman ?? total?.toString(),
                cashboxId: draft.cashboxId,
                actorId: _actorId,
                effectiveAt: effectiveAt,
                deliveredQuantity: deliveredCanonical,
                settledToman: settled,
                confirmedSnapshotId: draft.manufacturedPricingSnapshotId,
                confirmedWorkspaceId: draft.manufacturedWorkspaceId,
                confirmedIdentityKey: draft.manufacturedIdentityKey,
                confirmedFingerprint: draft.manufacturedSnapshotFingerprint,
                confirmedAgreedToman: draft.manufacturedAgreedConsiderationToman,
                opsWriter: writeQuickAddOps,
              )
            : (isSilver &&
                  (draft.operation == 'دریافت' || draft.operation == 'تحویل'))
            ? const ZarSilverQuickAddSubmission().submitNativeSettlement(
                cmds: cmds,
                permissions: _resolveFinancialPermissions(),
                workspaceId: widget.businessId,
                opsDocumentId: record.id,
                operation: draft.operation,
                personId: draft.personId,
                quantityGrams: qtyCanonical,
                fineness: draft.goldFineness ?? '',
                silverFinenessConfirmed: silverConfirmed,
                silverConfirmedFineness: draft.silverConfirmedFineness,
                cashboxId: draft.cashboxId,
                actorId: _actorId,
                effectiveAt: effectiveAt,
                settledToman: settled,
                opsWriter: writeQuickAddOps,
              )
            : cmds.postQuickAdd(
                permissions: _resolveFinancialPermissions(),
                workspaceId: widget.businessId,
                opsDocumentId: record.id,
                operation: draft.operation,
                assetLabel: assetLabelForPost,
                personId: draft.personId,
                amount: qtyCanonical,
                currencyCode: currencyCode,
                goldFineness: goldFinenessForPost,
                totalToman: total,
                cashboxId: draft.cashboxId,
                actorId: _actorId,
                effectiveAt: effectiveAt,
                deliveredQuantity: deliveredCanonical,
                settledToman: settled,
                pricingSnapshotId: pricingSnapshotId,
                meltedLotId: meltedLotId,
                acceptedQuotation: acceptedQuotation,
                silverFinenessConfirmed: draft.silverFinenessConfirmed,
                tx16ObligationId: draft.tx16ObligationId,
                tx16AgreedRateToman: draft.tx16AgreedRateToman,
                tx16AgreedRateAt: draft.tx16AgreedRateAt,
                tx16EquivalentToman: draft.tx16EquivalentToman,
                tx16TomanCashAmount: draft.tx16TomanCashAmount,
                tx16AgreementEventId: draft.tx16AgreementEventId,
                tx16ConfirmReceipt: draft.tx16ConfirmReceipt,
                beforePost: (meltedPlan != null && meltedPlan.isMelted)
                    ? () => meltedPlan!.createLotIfNeeded(_accountingRepo!)
                    : null,
                opsWriter: writeQuickAddOps,
              );
        if (!posted.allowed || posted.value == null) {
          throw FormatException(
            posted.denialFa ?? 'ثبت Quick Add مجاز نیست.',
          );
        }
        final summary = posted.value!;
        if (mounted && summary.persianLines.isNotEmpty) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(summary.persianLines.join(' · '))),
          );
        }
      }

      if (ZarAccountingFeatureFlags.foundationEnabled) {
        // Ops row already committed inside accounting+outbox txn.
        if (isSettlement) {
          _store.adoptUiSettlement(
            record,
            reminderPlan: reminderPlanToDomain(runtimePlan),
          );
        } else {
          _store.adoptUiDeal(record);
        }
      } else {
        await _store.saveRecord(
          record,
          auditAction: 'create',
          reminderPlan:
              isSettlement ? reminderPlanToDomain(runtimePlan) : null,
        );
      }

      final persisted = _store.recordById(record.id);
      if (persisted?.isObligation == true) {
        try {
          await _persistedReminders.reconcileRecord(persisted!);
        } catch (_) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text(
                  'اطلاعات ثبت شد، اما یادآوری دستگاه به‌روزرسانی نشد.',
                ),
              ),
            );
          }
        }
      }
      onSaved?.call(record.id);
      if (mounted) setState(() {});
    } finally {
      if (mounted) setState(() => _writing = false);
    }
  }

  /// Ensures each referenced coin type exists in the current workspace cloud
  /// catalog. Legacy shared ids (`coin-emami`, …) may be owned by another
  /// workspace; on collision we clone a scoped row and remap the deal lines.
  Future<List<ZarCoinLine>> _coinLinesBoundToWorkspace(
    List<ZarCoinLine> lines,
  ) async {
    final idMap = <String, String>{};
    for (final line in lines) {
      if (idMap.containsKey(line.coinTypeId)) continue;
      ZarCoinType? type;
      for (final row in _store.coinTypes) {
        if (row.id == line.coinTypeId) {
          type = row;
          break;
        }
      }
      if (type == null) {
        throw const FormatException(
          'نوع سکه پیدا نشد. از تنظیمات → انواع سکه را بررسی کنید.',
        );
      }
      try {
        await _store.saveCoinType(type);
        idMap[line.coinTypeId] = line.coinTypeId;
      } on ZarPocketBaseException catch (error) {
        final foreign = error.statusCode == 403 &&
            error.message.toLowerCase().contains('another workspace');
        if (!foreign && error.statusCode != 403) rethrow;
        final scoped = ZarCoinType(
          id: zarNewId('coin'),
          name: type.name,
          category: type.category,
          defaultWeightGrams: type.defaultWeightGrams,
          defaultFineness: type.defaultFineness,
          defaultPricingMethod: type.defaultPricingMethod,
          archived: type.archived,
          createdAt: type.createdAt,
          updatedAt: DateTime.now().toUtc(),
        );
        await _store.saveCoinType(scoped);
        idMap[line.coinTypeId] = scoped.id;
      }
    }
    return [
      for (final line in lines)
        ZarCoinLine(
          id: line.id,
          coinTypeId: idMap[line.coinTypeId] ?? line.coinTypeId,
          coinTypeNameSnapshot: line.coinTypeNameSnapshot,
          quantity: line.quantity,
          weightPerPieceGrams: line.weightPerPieceGrams,
          fineness: line.fineness,
        ),
    ];
  }

  Future<String> _saveCanonicalCoinQuickAdd(
    QuickAddDraft draft, {
    required bool isSettlement,
  }) async {
    if (draft.coinLines.isEmpty) {
      throw const FormatException('سطر سکه را کامل کنید.');
    }
    _ensureAccountingCoreReady();
    final cmds = _financialCommands;
    if (cmds == null) {
      throw const FormatException('Accounting Core برای Quick Add آماده نیست.');
    }
    final boundLines = await _coinLinesBoundToWorkspace(draft.coinLines);
    final typeIds = {for (final line in boundLines) line.coinTypeId};
    if (typeIds.length != 1) {
      throw const FormatException(
        'هر ثبت مالی سکه باید یک هویت کاتالوگ داشته باشد.',
      );
    }
    final total = isSettlement
        ? BigInt.from(draft.coinSettlementValuation?.totalToman.wholeTomans ?? 0)
        : BigInt.from(draft.coinDealPricing?.totalToman.wholeTomans ?? 0);
    if (!isSettlement && total <= BigInt.zero) {
      throw const FormatException('قیمت سکه را وارد کنید.');
    }
    final nowLocal = DateTime.now();
    final transactionTime = draft.time ?? TimeOfDay.fromDateTime(nowLocal);
    final gregorian = draft.date.toGregorian();
    final eventAt = DateTime(
      gregorian.year,
      gregorian.month,
      gregorian.day,
      transactionTime.hour,
      transactionTime.minute,
    ).toUtc();
    final id =
        (draft.operationIdentity != null &&
            draft.operationIdentity!.trim().isNotEmpty)
        ? draft.operationIdentity!.trim()
        : zarNewId('n');
    final nowMicros = DateTime.now().toUtc().microsecondsSinceEpoch;
    setState(() => _writing = true);
    try {
      void writeCoinOps() {
        if (isSettlement) {
          ZarCoinProductionOpsPersistence.writeSettlement(
            repo: _accountingRepo!,
            id: id,
            businessId: widget.businessId,
            personId: draft.personId,
            direction: draft.operation == 'دریافت' ? 'receive' : 'deliver',
            eventAt: eventAt,
            actorId: _actorId,
            nowMicros: nowMicros,
            lines: boundLines,
            cashboxId: draft.cashboxId,
            note: draft.note.isEmpty ? null : draft.note,
          );
          return;
        }
        ZarCoinProductionOpsPersistence.writeDeal(
          repo: _accountingRepo!,
          id: id,
          businessId: widget.businessId,
          type: draft.operation == 'فروش' ? 'sell' : 'buy',
          personId: draft.personId,
          eventAt: eventAt,
          actorId: _actorId,
          nowMicros: nowMicros,
          totalToman: total.toInt(),
          lines: boundLines,
          cashboxId: draft.cashboxId,
          note: draft.note.isEmpty ? null : draft.note,
          priced: [
            for (var i = 0; i < boundLines.length; i++)
              (
                method:
                    (draft.coinDealPricing != null &&
                        draft.coinDealPricing!.lines.length > i)
                    ? draft.coinDealPricing!.lines[i].method.name
                    : ZarCoinPricingMethod.perPiece.name,
                unitPriceToman:
                    (draft.coinDealPricing != null &&
                        draft.coinDealPricing!.lines.length > i)
                    ? draft.coinDealPricing!.lines[i].unitPriceToman.wholeTomans
                    : 0,
                rowTotalToman:
                    (draft.coinDealPricing != null &&
                        draft.coinDealPricing!.lines.length > i)
                    ? draft.coinDealPricing!.lines[i].rowTotalToman.wholeTomans
                    : 0,
              ),
          ],
        );
      }

      final posted = isSettlement
          ? const ZarCoinQuickAddSubmission().submitNativeSettlement(
              cmds: cmds,
              permissions: _resolveFinancialPermissions(),
              workspaceId: widget.businessId,
              opsDocumentId: id,
              operation: draft.operation,
              personId: draft.personId,
              coinLines: boundLines,
              cashboxId: draft.cashboxId,
              actorId: _actorId,
              effectiveAt: eventAt,
              opsWriter: writeCoinOps,
            )
          : const ZarCoinQuickAddSubmission().submit(
              cmds: cmds,
              permissions: _resolveFinancialPermissions(),
              workspaceId: widget.businessId,
              opsDocumentId: id,
              operation: draft.operation,
              personId: draft.personId,
              coinLines: boundLines,
              totalToman: total,
              cashboxId: draft.cashboxId,
              actorId: _actorId,
              effectiveAt: eventAt,
              deliveredQuantity: (draft.deliveredQuantity ?? '').trim(),
              settledToman:
                  (draft.settledToman == null ||
                      draft.settledToman!.trim().isEmpty)
                  ? null
                  : BigInt.parse(
                      normalizeDecimal(draft.settledToman!).split('.').first,
                    ),
              opsWriter: writeCoinOps,
            );
      if (!posted.allowed || posted.value == null) {
        throw FormatException(posted.denialFa ?? 'ثبت سکه مجاز نیست.');
      }
      if (mounted) setState(() {});
      return id;
    } finally {
      if (mounted) setState(() => _writing = false);
    }
  }

  Future<String> _saveCoinQuickAdd(
    QuickAddDraft draft, {
    required bool isSettlement,
  }) async {
    if (draft.coinLines.isEmpty) {
      throw const FormatException('سطر سکه را کامل کنید.');
    }
    if (!isSettlement && draft.coinDealPricing == null) {
      throw const FormatException('قیمت سکه را وارد کنید.');
    }
    final nowLocal = DateTime.now();
    final now = nowLocal.toUtc();
    final transactionTime = draft.time ?? TimeOfDay.fromDateTime(nowLocal);
    final gregorian = draft.date.toGregorian();
    final eventAt = DateTime(
      gregorian.year,
      gregorian.month,
      gregorian.day,
      transactionTime.hour,
      transactionTime.minute,
    ).toUtc();
    final id = zarNewId('n');
    setState(() => _writing = true);
    try {
      final boundLines = await _coinLinesBoundToWorkspace(draft.coinLines);
      final amount = ZarCoinBundleAmount(boundLines);
      if (isSettlement) {
        final runtimePlan = _quickAddReminderPlan(draft);
        await _store.saveCoinSettlement(
          ZarSettlement(
            id: id,
            businessId: widget.businessId,
            personId: draft.personId,
            direction: draft.operation == 'دریافت'
                ? ZarSettlementDirection.receive
                : ZarSettlementDirection.deliver,
            amount: amount,
            scheduledAt: eventAt,
            hasTime: true,
            reminderPlan: reminderPlanToDomain(runtimePlan),
            coinValuation: draft.coinSettlementValuation,
            note: draft.note.isEmpty ? null : draft.note,
            createdBy: _bridge.userId,
            createdAt: now,
            updatedAt: now,
          ),
        );
      } else {
        await _store.saveCoinDeal(
          ZarDeal(
            id: id,
            businessId: widget.businessId,
            type: draft.operation == 'خرید'
                ? ZarDealType.buy
                : ZarDealType.sell,
            personId: draft.personId,
            amount: amount,
            pricing: draft.coinDealPricing,
            dealAt: eventAt,
            note: draft.note.isEmpty ? null : draft.note,
            createdBy: _bridge.userId,
            createdAt: now,
            updatedAt: now,
          ),
        );
      }
      final persisted = _store.recordById(id);
      if (persisted?.isObligation == true) {
        await _persistedReminders.reconcileRecord(persisted!);
      }
      if (mounted) setState(() {});
      return id;
    } finally {
      if (mounted) setState(() => _writing = false);
    }
  }

  Future<void> _archivePerson(AppPerson person) async {
    final shouldArchive = await confirmArchiveWithOpenObligations(
      context,
      openObligations: _store.openCountFor(person.id),
    );
    if (!mounted || !shouldArchive) return;
    final saved = await _runWrite(() => _store.archivePerson(person));
    if (mounted && saved) Navigator.of(context).maybePop();
  }

  Future<bool> _restorePerson(String personId) async {
    final person = _store.personById(personId);
    if (person == null) return false;
    return _runWrite(() => _store.restorePerson(person));
  }

  Future<bool> _updateRecord(
    AppRecord updated, {
    String action = 'edit',
  }) async {
    final saved = await _runWrite(
      () => _store.saveRecord(updated, auditAction: action),
    );
    if (!saved) return false;
    final persisted = _store.recordById(updated.id);
    if (persisted != null) {
      try {
        await _persistedReminders.reconcileRecord(persisted);
      } catch (_) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'اطلاعات ثبت شد، اما یادآوری دستگاه به‌روزرسانی نشد.',
              ),
            ),
          );
        }
      }
    }
    return true;
  }

  Future<void> _openQuickAdd({
    String? initialOperation,
    String? initialAsset,
    String? initialCurrencyCode,
    String? initialGoldFineness,
    String? initialCoinTypeId,
    String? initialPersonId,
    Jalali? initialDate,
  }) async {
    String? savedRecordId;
    final recentPeople = <AppPerson>[];
    final seenPeople = <String>{};
    for (final record in _store.records) {
      if (seenPeople.add(record.personId)) {
        final person = _store.personById(record.personId);
        if (person != null && !person.archived) recentPeople.add(person);
      }
      if (recentPeople.length == 3) break;
    }
    final preferredCashboxId = await _activeCashboxPrefs.resolve(
      widget.businessId,
      _store.cashboxes,
    );
    if (!mounted) return;

    // Industry-adaptive prefill from workspace profile (if configured).
    var resolvedAsset = initialAsset;
    var resolvedCurrency = initialCurrencyCode;
    var resolvedFineness = initialGoldFineness;
    List<String>? enabledAssetLabels;
    try {
      final profile = _industryPrefs.profileFor(
        workspaceId: widget.businessId,
        userId: _actorId,
      );
      final form = initialOperation == 'فروش'
          ? ZarAdaptiveExperience.tradeFormForSell(profile)
          : ZarAdaptiveExperience.tradeFormForBuy(profile);
      enabledAssetLabels = [
        for (final a in profile.capabilities.tradingAssets.identities)
          if (a.key.startsWith('currency:')) 'ارز'
          else if (a.key.startsWith('gold:')) 'طلا'
          else if (a.key.startsWith('silver:')) 'نقره'
          else if (a.key.startsWith('coin:')) 'سکه',
      ].toSet().toList(growable: false);
      if (form.skipAssetPicker && form.prefilledAsset != null) {
        final pref = form.prefilledAsset!;
        if (pref.key.startsWith('currency:')) {
          resolvedAsset = 'ارز';
          resolvedCurrency ??= pref.key.substring('currency:'.length);
        } else if (pref.key.startsWith('gold:')) {
          resolvedAsset = 'طلا';
          resolvedFineness ??= pref.key.substring('gold:'.length);
        } else if (pref.key.startsWith('silver:')) {
          resolvedAsset = 'نقره';
        }
      }
    } catch (_) {
      // No industry profile yet — keep caller defaults.
    }

    final result = await showModalBottomSheet<QuickAddDraft>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      isDismissible: !_writing,
      enableDrag: !_writing,
      builder: (_) => ConfirmedQuickAddSheet(
        people: _store.activePeople,
        recentPeople: recentPeople,
        coinTypes: _store.coinTypes,
        currencies: _store.currencyTypes,
        cashboxes: _store.cashboxes,
        preferredCashboxId: preferredCashboxId,
        balanceFor: _personBalanceFor,
        tx16ObligationRemainingFor: (personId, obligationId) {
          final repo = _accountingRepo;
          if (repo == null || !repo.isReady) return null;
          final obligation = repo.memoryStore.obligations[obligationId];
          if (obligation == null || obligation.personId != personId) return null;
          return obligation.remainingQuantity;
        },
        deals: _store.deals,
        initialOperation: initialOperation,
        initialAsset: resolvedAsset,
        initialCurrencyCode: resolvedCurrency,
        initialGoldFineness: resolvedFineness,
        initialCoinTypeId: initialCoinTypeId,
        initialPersonId: initialPersonId,
        initialDate: initialDate,
        enabledTradingAssetLabels: enabledAssetLabels,
        manufacturedCommercialPreview: (pieceId) {
          if (!ZarAccountingFeatureFlags.manufacturedWageDiscountPostingEnabled) {
            return const <String>[];
          }
          final repo = _accountingRepo;
          if (repo == null || !repo.isReady) return const <String>[];
          try {
            return ZarManufacturedQuickAddSubmission.resolveLatestConfirmation(
                  db: repo.db,
                  workspaceId: widget.businessId,
                  pieceId: pieceId,
                  actorId: _actorId,
                  permissions: _resolveFinancialPermissions(),
                )?.persianConfirmationLines() ??
                const <String>[];
          } on Object {
            return const <String>[];
          }
        },
        manufacturedCommercialConfirmation: (pieceId) {
          if (!ZarAccountingFeatureFlags.manufacturedWageDiscountPostingEnabled) {
            return null;
          }
          final repo = _accountingRepo;
          if (repo == null || !repo.isReady) return null;
          try {
            return ZarManufacturedQuickAddSubmission.resolveLatestConfirmation(
              db: repo.db,
              workspaceId: widget.businessId,
              pieceId: pieceId,
              actorId: _actorId,
              permissions: _resolveFinancialPermissions(),
            );
          } on Object {
            return null;
          }
        },
        onSave: (draft) => _saveQuickAddDraftOrThrow(
          draft,
          onSaved: (id) => savedRecordId = id,
        ),
        onReload: _refreshFromServer,
        initialReminder: reminderPresetLabel(
          _notificationPreferences.defaultReminderMinutes,
        ),
      ),
    );
    if (!mounted || result == null || savedRecordId == null) return;
    final record = _store.recordById(savedRecordId!);
    final source = _store.settlementById(savedRecordId!);
    if (record != null &&
        source != null &&
        zarWholeToman(source.amount) != null) {
      await _openAllocation(record);
    }
  }

  String _reminderSummary(AppRecord record) {
    final plan = _store.reminderPlanFor(record.id);
    final enabled = plan.rules.where((rule) => rule.enabled).length;
    if (enabled == 0 && plan.snoozedUntil == null) return 'بدون یادآوری';
    if (plan.snoozedUntil != null) {
      return enabled == 0
          ? 'یک تعویق فعال'
          : '${toPersianDigits(enabled.toString())} یادآوری + تعویق';
    }
    return '${toPersianDigits(enabled.toString())} یادآوری فعال';
  }

  Future<DateTime?> _pickCustomReminderTime(AppRecord record) async {
    final date = await pickJalaliDate(context, record.date);
    if (!mounted || date == null) return null;
    final time = await pickCupertinoTime(context, record.time);
    if (!mounted) return null;
    return dueDateTimeFromJalali(date, time);
  }

  Future<void> _openReminderEditor(AppRecord record) async {
    final plan = await showModalBottomSheet<ZarReminderPlan>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => ReminderPlanEditorSheet(
        initialPlan: _store.reminderPlanFor(record.id),
        onPickCustomTime: () => _pickCustomReminderTime(record),
      ),
    );
    if (plan == null) return;

    final saved = await _runWrite(
      () => _store.saveReminderPlan(
        record.id,
        plan,
        auditAction: 'reminder_update',
      ),
    );
    if (!saved) return;
    final persisted = _store.recordById(record.id);
    if (persisted != null) {
      try {
        await _persistedReminders.reconcileRecord(persisted);
      } catch (_) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'یادآوری ذخیره شد، اما اعلان دستگاه به‌روزرسانی نشد.',
              ),
            ),
          );
        }
      }
    }
  }

  Future<void> _openAllocation(AppRecord record) async {
    final source = _store.settlementById(record.id);
    if (source == null ||
        zarWholeToman(source.amount) == null ||
        source.status == ZarSettlementStatus.cancelled) {
      return;
    }
    // Incomplete / unavailable canonical person balance must not authorize
    // balance-dependent allocations.
    final personBalRead = _personBalanceRead(source.personId);
    if (personBalRead.isUnavailable ||
        personBalRead.value?.completeness ==
            ZarReportCompleteness.incomplete) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              personBalRead.reasonFa ??
                  'مانده شخص ناقص/ناموجود است؛ تخصیص مسدود شد.',
            ),
          ),
        );
      }
      return;
    }
    final initial = _store.paymentAllocations
        .where((row) => row.settlementId == record.id)
        .toList();
    final others = _store.paymentAllocations
        .where((row) => row.settlementId != record.id)
        .toList();
    final projection = const ZarCustomerOperationalBalanceProjector().project(
      personId: source.personId,
      deals: _store.deals,
      settlements: _store.settlements,
      allocations: others,
    );
    final targets = projection.obligations
        .where(
          (target) =>
              target.direction == source.direction &&
              !(target.targetType == ZarPaymentAllocationTarget.settlement &&
                  (target.targetId == source.id ||
                      others.any(
                        (row) => row.settlementId == target.targetId,
                      ))) &&
              target.remainingToman > BigInt.zero,
        )
        .toList();
    // Do not silently discard a relationship whose target has since closed.
    for (final row in initial) {
      if (!targets.any(
        (target) =>
            target.targetType == row.targetType &&
            target.targetId == row.targetId,
      )) {
        targets.add(
          ZarCustomerTomanObligation(
            targetType: row.targetType,
            targetId: row.targetId,
            direction: source.direction,
            originalToman: BigInt.from(row.amount.wholeTomans),
            allocatedToman: BigInt.zero,
          ),
        );
      }
    }
    await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => PaymentAllocationSheet(
        source: source,
        targets: targets,
        initial: initial,
        targetLabel: (target) {
          final item = _store.recordById(target.targetId);
          return item == null
              ? 'تعهد قبلی'
              : '${item.operationDisplayLabel} ${item.assetLabel} — ${formatJalaliDate(item.date)}';
        },
        onSave: (rows) async {
          if (_writing) throw StateError('Write already in progress.');
          setState(() => _writing = true);
          try {
            final result = await _writes.run(
              () => _store.savePaymentAllocations(record.id, rows),
            );
            if (!result.succeeded) {
              throw result.error ??
                  StateError('Allocation was not persisted.');
            }
            if (mounted) setState(() {});
          } finally {
            if (mounted) setState(() => _writing = false);
          }
        },
        onReload: _refreshFromServer,
      ),
    );
    if (mounted) setState(() {});
  }

  Future<void> _openRecord(AppRecord record) async {
    if (record.type == RecordType.deal) {
      await showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        builder: (_) => HistoryDealDetailSheet(
          record: record,
          personName: _store.personName(record.personId),
          cashboxAttribution: zarCashboxAttributionForId(
            record.cashboxId,
            _store.cashboxes,
          ),
          cashboxName: record.cashboxId?.trim().isNotEmpty == true
              ? zarResolveCashboxName(record.cashboxId, _store.cashboxes)
              : null,
          actorEmails: _actorEmails,
          accountingStatus: _dealAccountingStatus(record),
          linkedSettlements: records
              .where((item) =>
                  item.dealId == record.id ||
                  record.linkedSettlementIds.contains(item.id))
              .toList(growable: false),
          onOpenSettlement: (settlement) {
            Navigator.of(context).pop();
            unawaited(_openRecord(settlement));
          },
          onCancelDeal: _actorIsOwner &&
                  record.status == SettlementStatus.open
              ? () async {
                  Navigator.of(context).pop();
                  await _runWrite(() => _store.cancelDeal(record.id));
                  if (mounted) setState(() {});
                }
              : null,
          onReverseDeal: _actorIsOwner &&
                  record.status == SettlementStatus.completed
              ? () async {
                  Navigator.of(context).pop();
                  await _runWrite(() => _store.reverseDeal(record.id));
                  if (mounted) setState(() {});
                }
              : null,
        ),
      );
      return;
    }

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) {
        // Keep a live copy so note/date edits refresh in-sheet without
        // forcing the user to dismiss and reopen the settlement detail.
        var current = record;
        return StatefulBuilder(
          builder: (sheetContext, setSheetState) {
            void adopt(AppRecord next) {
              current = _store.recordById(next.id) ?? next;
              setSheetState(() {});
            }

            return RepositorySettlementActionSheet(
              record: current,
              personName: _store.personName(current.personId),
              cashboxAttribution: zarCashboxAttributionForId(
                current.cashboxId,
                _store.cashboxes,
              ),
              cashboxName: current.cashboxId?.trim().isNotEmpty == true
                  ? zarResolveCashboxName(
                      current.cashboxId,
                      _store.cashboxes,
                    )
                  : null,
              actorEmails: _actorEmails,
              reminderSummary: _reminderSummary(current),
              allocationSummary:
                  _store.settlementById(current.id) != null &&
                      zarWholeToman(
                            _store.settlementById(current.id)!.amount,
                          ) !=
                          null
                  ? (_store.paymentAllocations.any(
                          (row) => row.settlementId == current.id,
                        )
                        ? 'تخصیص صریح ثبت شده است'
                        : '${current.operationDisplayLabel} آزاد — بدون تخصیص')
                  : null,
              onAllocate:
                  _store.settlementById(current.id) != null &&
                      zarWholeToman(
                            _store.settlementById(current.id)!.amount,
                          ) !=
                          null &&
                      current.status != SettlementStatus.cancelled
                  ? () async {
                      Navigator.of(context).pop();
                      await _openAllocation(current);
                    }
                  : null,
              onComplete: () async {
                final remaining = _store.remainingSettlementToman(current.id);
                final original = _store.settlementById(current.id);
                if (remaining != null &&
                    original != null &&
                    remaining != zarWholeToman(original.amount)) {
                  final confirmed = await showDialog<bool>(
                    context: context,
                    builder: (dialogContext) => AlertDialog(
                      title: const Text('انجام باقی‌مانده تعهد'),
                      content: Text(
                        'فقط ${ZarAmountFormatter.toman(remaining)} باقی‌مانده ${current.operationDisplayLabel} می‌شود. بخش‌های قبلی دوباره محاسبه نمی‌شوند.',
                      ),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(dialogContext, false),
                          child: const Text('بازگشت'),
                        ),
                        FilledButton(
                          onPressed: () => Navigator.pop(dialogContext, true),
                          child: const Text('تأیید انجام باقی‌مانده'),
                        ),
                      ],
                    ),
                  );
                  if (confirmed != true) return;
                }
                final saved = await _updateRecord(
                  current.copyWith(status: SettlementStatus.completed),
                  action: 'complete',
                );
                if (mounted && saved) Navigator.of(context).pop();
              },
              onCancel: _actorIsOwner &&
                      current.status == SettlementStatus.open
                  ? () async {
                      final saved = await _updateRecord(
                        current.copyWith(status: SettlementStatus.cancelled),
                        action: 'cancel',
                      );
                      if (mounted && saved) Navigator.of(context).pop();
                    }
                  : null,
              onReverse: _actorIsOwner &&
                      current.status == SettlementStatus.completed
                  ? () async {
                      Navigator.of(context).pop();
                      await _runWrite(
                        () => _store.reverseSettlement(current.id),
                      );
                      if (mounted) setState(() {});
                    }
                  : null,
              onEdit: () async {
                final edited = await showModalBottomSheet<AppRecord>(
                  context: context,
                  isScrollControlled: true,
                  useSafeArea: true,
                  builder: (_) => ConfirmedRecordEditorSheet(
                    record: current,
                    personName: _store.personName(current.personId),
                    currencies: _store.currencyTypes,
                    cashboxes: _store.cashboxes,
                    onSave: (updated) => _saveRecordOrThrow(updated),
                    onReload: _refreshFromServer,
                  ),
                );
                if (!mounted || edited == null) return;
                adopt(edited);
              },
              onReschedule: () async {
                final date = await pickJalaliDate(context, current.date);
                if (!mounted || date == null) return;
                final time = await pickCupertinoTime(context, current.time);
                if (!mounted) return;
                final next = current.copyWith(date: date, time: time);
                final saved = await _updateRecord(next, action: 'reschedule');
                if (!mounted) return;
                if (saved) {
                  adopt(next);
                  Navigator.of(context).pop();
                }
              },
              onEditReminders: () => unawaited(_openReminderEditor(current)),
              onSnooze: () async {
                final value = await showReminderPickerBottomSheet(
                  context,
                  initialDate: current.date,
                  initialTime: current.time,
                  initialSelection: reminderPresetLabel(
                    _notificationPreferences.defaultSnoozeMinutes,
                  ),
                );
                if (value == null) return;
                final until = dueDateTimeFromJalali(value.$1, value.$2);
                final plan = _store.reminderPlanFor(current.id);
                final snoozed = plan.copyWith(snoozedUntil: until.toUtc());
                final saved = await _runWrite(
                  () => _store.saveReminderPlan(
                    current.id,
                    snoozed,
                    auditAction: 'snooze',
                  ),
                );
                if (!saved) return;
                final persisted = _store.recordById(current.id);
                if (persisted != null) {
                  try {
                    await _persistedReminders.reconcileRecord(persisted);
                  } catch (_) {}
                }
                if (mounted) Navigator.of(context).pop();
              },
            );
          },
        );
      },
    );
  }

  Future<void> _openArchive() async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ArchivedPeopleScreen(
          people: _store.archivedPeople
              .map(
                (person) => ArchivedPersonViewData(
                  id: person.id,
                  name: person.name,
                  phone: person.phone,
                  openObligations: _store.openCountFor(person.id),
                  dealCount: records
                      .where(
                        (item) =>
                            item.personId == person.id &&
                            item.type == RecordType.deal,
                      )
                      .length,
                ),
              )
              .toList(growable: false),
          onOpenPerson: (id) {
            final person = _store.personById(id);
            if (person != null) {
              Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => _buildPersonDetail(person)),
              );
            }
          },
          onRestore: (id) async {
            final restored = await _restorePerson(id);
            if (mounted && restored) Navigator.of(context).pop();
          },
        ),
      ),
    );
    if (mounted) setState(() {});
  }

  Widget _buildPersonDetail(AppPerson person) => AnimatedBuilder(
    animation: _store,
    builder: (context, _) {
      final currentPerson = _store.personById(person.id) ?? person;
      final personRead = _personBalanceRead(person.id);
      final balUnavailable = personRead.isUnavailable;
      final personBal = personRead.value;
      final incomplete =
          personBal?.completeness == ZarReportCompleteness.incomplete;
      // Do not present legacy position/ledger as authoritative when financial
      // read is denied/unavailable.
      return PersonDetailScreen(
        person: currentPerson,
        records: records,
        position: balUnavailable
            ? const ZarCustomerPosition.empty()
            : _store.customerPositionFor(person.id),
        balance: balUnavailable ? null : personBal,
        financialUnavailable: balUnavailable || incomplete,
        ledger: balUnavailable ? null : _store.ledgerFor(person.id),
        onShareStatement: (balUnavailable || incomplete || personBal == null)
            ? () {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      personRead.reasonFa ??
                          'منبع مالی ناموجود/ناقص است؛ خروجی صورتحساب مسدود شد.',
                    ),
                  ),
                );
              }
            : () => unawaited(
                  showPersonStatementShareOptions(
                    context,
                    person: currentPerson,
                    balance: personBal,
                    records: records,
                    ledger: _store.ledgerFor(person.id),
                  ),
                ),
        onShareBalanceBucket: (balUnavailable || incomplete)
            ? null
            : (bucket) => unawaited(
                  showBalanceBucketShareOptions(
                    context,
                    person: currentPerson,
                    bucket: bucket,
                  ),
                ),
        onQuickEntry: (balUnavailable || incomplete)
            ? () {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      personRead.reasonFa ??
                          (incomplete
                              ? 'مانده شخص ناقص است؛ Quick Add مسدود شد.'
                              : 'منبع مالی ناموجود است؛ Quick Add مسدود شد.'),
                    ),
                  ),
                );
              }
            : () => unawaited(
                  _openQuickAdd(initialPersonId: currentPerson.id),
                ),
        personName: _store.personName,
        onTapRecord: _openRecord,
        onEditPerson: (target) async {
          await showModalBottomSheet<AppPerson>(
            context: context,
            isScrollControlled: true,
            useSafeArea: true,
            builder: (_) => ConfirmedPersonEditorSheet(
              existing: target,
              onSave: _savePersonOrThrow,
              onReload: _refreshFromServer,
            ),
          );
        },
        onArchivePerson: (_) => _archivePerson(currentPerson),
        fxPersonFa: (_accountingRepo != null && _accountingRepo!.isReady)
            ? [
                ZarFxProductionConsumers.person(
                  accountingRepo: _accountingRepo!,
                  permissions: _resolveFinancialPermissions(),
                  workspaceId: widget.businessId,
                  actorId: _actorId,
                  personId: currentPerson.id,
                ).personFa,
                if (ZarAccountingFeatureFlags.fxArConversionSettlementEnabled)
                  ZarTx16ProductionConsumers.person(
                    accountingRepo: _accountingRepo!,
                    permissions: _resolveFinancialPermissions(),
                    workspaceId: widget.businessId,
                    actorId: _actorId,
                    personId: currentPerson.id,
                  ).textFa,
              ].where((s) => s.trim().isNotEmpty && s.trim() != 'ناموجود').join(' · ')
            : null,
        coinPersonFa: (_accountingRepo != null && _accountingRepo!.isReady)
            ? ZarCoinProductionConsumers.person(
                accountingRepo: _accountingRepo!,
                permissions: _resolveFinancialPermissions(),
                workspaceId: widget.businessId,
                actorId: _actorId,
                personId: currentPerson.id,
              ).personFa
            : null,
        silverPersonFa: (_accountingRepo != null && _accountingRepo!.isReady)
            ? ZarSilverProductionConsumers.person(
                accountingRepo: _accountingRepo!,
                permissions: _resolveFinancialPermissions(),
                workspaceId: widget.businessId,
                actorId: _actorId,
                personId: currentPerson.id,
              ).personFa
            : null,
        jewelryPersonFa: (_accountingRepo != null && _accountingRepo!.isReady)
            ? ZarJewelryProductionConsumers.person(
                accountingRepo: _accountingRepo!,
                permissions: _resolveFinancialPermissions(),
                workspaceId: widget.businessId,
                actorId: _actorId,
                personId: currentPerson.id,
              ).personFa
            : null,
        bankPosCheckFa: _e2hSurfaceAvailable()
            ? ZarE2hProductionConsumers.person(
                accountingRepo: _accountingRepo!,
                permissions: _resolveFinancialPermissions(),
                workspaceId: widget.businessId,
                actorId: _actorId,
                personId: currentPerson.id,
              ).personFa
            : null,
      );
    },
  );

  List<ZarNotificationItem> _notificationItemsFor(
    Iterable<AppRecord> source, {
    bool overdue = false,
  }) => source
      .map((record) {
        final content = const ZarNotificationContentPolicy().forRecord(
          record: record,
          personName: _store.personName(record.personId),
          privacy: _notificationPreferences.privacy,
        );
        // Overdue buckets span past days — include the Jalali date so a
        // due time like ۱۸:۰۴ is not read as «later today».
        final timeLabel = overdue
            ? '${formatJalaliDate(record.date)} · ${record.timeLabel()}'
            : record.timeLabel();
        return ZarNotificationItem(
          id: 'notification-${record.id}',
          recordId: record.id,
          title: content.title,
          subtitle: content.body,
          timeLabel: timeLabel,
          isOverdue: overdue,
        );
      })
      .toList(growable: false);

  Future<void> _openNotificationCenter() async {
    _seenNotificationRecordIds.addAll(
      openObligations.map((record) => record.id),
    );
    if (mounted) setState(() {});
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => AnimatedBuilder(
          animation: Listenable.merge([
            _store,
            ZarNativeNotificationRuntime.instance,
          ]),
          builder: (_, _) {
            final currentTime = DateTime.now();
            final currentDate = Jalali.fromDateTime(currentTime);
            return NotificationCenterScreen(
              overdue: _notificationItemsFor(
                openObligations.where(
                  (record) => isRecordOverdueAt(record, currentTime),
                ),
                overdue: true,
              ),
              today: _notificationItemsFor(
                openObligations.where(
                  (record) =>
                      isSameJalali(record.date, currentDate) &&
                      !isRecordOverdueAt(record, currentTime),
                ),
              ),
              upcoming: _notificationItemsFor(
                openObligations.where(
                  (record) => record.date.compareTo(currentDate) > 0,
                ),
              ),
              onOpenRecord: (recordId) {
                final target = _store.recordById(recordId);
                Navigator.of(context).pop();
                if (target != null) unawaited(_openRecord(target));
              },
              onOpenSettings: _openNotificationSettings,
            );
          },
        ),
      ),
    );
  }

  Future<void> _openNotificationSettings() async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => NotificationSettingsScreen(
          initial: _notificationPreferences,
          onChanged: (value) =>
              setState(() => _notificationPreferences = value),
        ),
      ),
    );
  }

  Future<void> _openBackup() async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (settingsContext) => Scaffold(
          appBar: AppBar(title: const Text('تنظیمات')),
          body: ListView(
            children: [
              ListTile(
                leading: const Icon(Icons.palette_outlined),
                title: const Text('ظاهر برنامه'),
                subtitle: const Text('تم آتلیه / پالس / درخشان · روشن و تیره'),
                onTap: () {
                  Navigator.of(settingsContext).push(
                    MaterialPageRoute(
                      builder: (_) => ZarAppearanceSettingsScreen(
                        settings: widget.appearance,
                        onChanged: (next) {
                          widget.onAppearanceChanged?.call(next);
                        },
                      ),
                    ),
                  );
                },
              ),
              if (ZarAccountingFeatureFlags.foundationEnabled)
                ListTile(
                  leading: const Icon(Icons.storefront_outlined),
                  title: const Text('پروفایل صنف (آزمایشی)'),
                  subtitle: Text(
                    zarLabIndustryTitleFa(_labIndustryActivity),
                  ),
                  onTap: () {
                    Navigator.of(settingsContext).push(
                      MaterialPageRoute(
                        builder: (_) => ZarLabIndustryProfileScreen(
                          workspaceId: widget.businessId,
                          selected: _labIndustryActivity,
                          onSelected: (next) {
                            unawaited(_setLabIndustry(next));
                            Navigator.of(settingsContext).pop();
                          },
                        ),
                      ),
                    );
                  },
                ),
              ListTile(
                leading: const Icon(Icons.cloud_outlined),
                title: const Text('پشتیبان، اعضا و حساب'),
                onTap: () {
                  Navigator.of(settingsContext).push(
                    MaterialPageRoute(
                      builder: (_) => BackupScreen(
                        manager: _backupManager,
                        onOpenCoinCatalog: _openCoinCatalog,
                        onOpenCashboxCatalog: _openCashboxCatalog,
                        onOpenCurrencyCatalog: _openCurrencyCatalog,
                        onOpenCommercialInventory: _openCommercialInventory,
                        account: widget.account,
                        deviceAttribution: _deviceAttribution,
                        workspaceMembership: widget.workspaceMembership,
                        onSwitchWorkspace: widget.onSwitchWorkspace,
                        onWorkspaceRenamed: (name) {
                          _store.setWorkspaceDisplayName(name);
                          if (mounted) setState(() {});
                        },
                      ),
                    ),
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
    if (mounted) setState(() {});
  }

  Future<void> _catalogWrite(Future<void> Function() action) async {
    if (_writing) throw StateError('Write already in progress.');
    setState(() => _writing = true);
    try {
      final result = await _writes.run(action);
      if (!result.succeeded) {
        throw result.error ?? StateError('Catalog write failed.');
      }
      if (mounted) setState(() {});
    } finally {
      if (mounted) setState(() => _writing = false);
    }
  }

  Future<void> _openCoinCatalog() async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => CoinCatalogScreen(
          types: _store.coinTypes,
          onSave: (value) => _catalogWrite(() => _store.saveCoinType(value)),
          onArchive: (value) =>
              _catalogWrite(() => _store.archiveCoinType(value)),
          onRestore: (value) =>
              _catalogWrite(() => _store.restoreCoinType(value)),
          onReload: _refreshFromServer,
        ),
      ),
    );
  }

  Future<void> _openCurrencyCatalog() async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => CurrencyCatalogScreen(
          types: _store.currencyTypes,
          onSave: (value) =>
              _catalogWrite(() => _store.saveCurrencyType(value)),
          onArchive: (value) =>
              _catalogWrite(() => _store.archiveCurrencyType(value)),
          onRestore: (value) =>
              _catalogWrite(() => _store.restoreCurrencyType(value)),
          onReload: _refreshFromServer,
        ),
      ),
    );
  }

  Future<void> _openCashboxCatalog() async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => CashboxCatalogScreen(
          cashboxes: _store.cashboxes,
          onSave: (value) => _catalogWrite(() => _store.saveCashbox(value)),
          onArchive: (value) =>
              _catalogWrite(() => _store.archiveCashbox(value)),
          onRestore: (value) =>
              _catalogWrite(() => _store.restoreCashbox(value)),
          onReload: _refreshFromServer,
        ),
      ),
    );
  }

  Future<void> _openCommercialInventory() async {
    if (ZarAccountingFeatureFlags.foundationEnabled) {
      // One cashbox concept — do not open competing commercial inventory.
      _cashboxTab.value = 0;
      setState(() => _index = 1);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'موجودی فیزیکی از صندوق یکپارچه خوانده می‌شود.',
            ),
          ),
        );
      }
      return;
    }
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => OperationalInventoryScreen(
          projection: const ZarOperationalInventoryProjector().project(
            deals: _store.deals,
            settlements: _store.settlements,
            allocations: _store.paymentAllocations,
          ),
          personName: _store.personName,
          stateListenable: _store,
          projectionBuilder: () => const ZarOperationalInventoryProjector()
              .project(
            deals: _store.deals,
            settlements: _store.settlements,
            allocations: _store.paymentAllocations,
          ),
          onOpenRecord: (id) {
            final record = _store.recordById(id);
            if (record != null) unawaited(_openRecord(record));
          },
        ),
      ),
    );
  }

  Future<void> _openPending(ZarSettlementDirection direction) async {
    final filtered = <AppRecord>[
      ...openObligations.where(
        (record) => direction == ZarSettlementDirection.receive
            ? record.operationLabel == 'دریافت'
            : record.operationLabel == 'تحویل' ||
                record.operationLabel == 'پرداخت',
      ),
    ];
    if (ZarAccountingFeatureFlags.foundationEnabled &&
        _accountingRepo != null &&
        _accountingRepo!.isReady) {
      final linked =
          const ZarCanonicalHomeObligationsProjector().openLinkedRecordIds(
            store: _accountingRepo!.memoryStore,
            direction: direction,
          );
      final seen = filtered.map((r) => r.id).toSet();
      for (final id in linked) {
        if (!seen.add(id)) continue;
        final record = _store.recordById(id);
        if (record != null) filtered.add(record);
      }
    }
    final now = DateTime.now();
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => OperationalPendingScreen(
          title: direction == ZarSettlementDirection.receive
              ? 'در انتظار دریافت'
              : 'در انتظار پرداخت',
          records: filtered,
          personName: _store.personName,
          onOpenRecord: _openRecord,
          overdueRecordIds: filtered
              .where((record) => isRecordOverdueAt(record, now))
              .map((record) => record.id)
              .toSet(),
        ),
      ),
    );
  }

  Future<void> _openOverdue() async {
    final now = DateTime.now();
    final filtered = openObligations
        .where((record) => isRecordOverdueAt(record, now))
        .toList(growable: false);
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => OperationalPendingScreen(
          title: 'عقب‌افتاده',
          records: filtered,
          personName: _store.personName,
          onOpenRecord: _openRecord,
          overdueRecordIds: filtered.map((record) => record.id).toSet(),
        ),
      ),
    );
  }

  Future<void> _openDailyReport([Jalali? day]) async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => OperationalDailyReportScreen(
          deals: _store.deals,
          settlements: _store.settlements,
          records: records,
          cashboxes: _store.cashboxes,
          personName: _store.personName,
          onOpenRecord: _openRecord,
          initialDay: day?.toDateTime(),
          stateListenable: _store,
          dealsBuilder: () => _store.deals,
          settlementsBuilder: () => _store.settlements,
          recordsBuilder: () => _store.records,
          cashboxesBuilder: () => _store.cashboxes,
        ),
      ),
    );
  }

  ZarUserPermissionSnapshot _resolveFinancialPermissions() {
    // Local-first / preview (no cloud account): device acts as owner.
    if (widget.account == null) {
      return ZarUserPermissionSnapshot.localOwner(
        userId: _actorId,
        workspaceId: widget.businessId,
      );
    }
    final membership = widget.workspaceMembership;
    if (membership == null) {
      return ZarUserPermissionSnapshot.denied(_actorId);
    }
    // Trusted role from last membership refresh — never hardcode grants.
    final role = _actorMembershipRole;
    return ZarUserPermissionSnapshot.fromMembership(
      userId: _actorId,
      workspaceId: membership.workspaceId,
      expectedWorkspaceId: widget.businessId,
      role: role,
      isActiveMember: role != null,
    );
  }


  Future<void> _openFinancialReports() async {
    final accounting = _accountingRepo;
    if (accounting == null || !accounting.isReady) {
      if (!mounted) return;
      final foundationOn = ZarAccountingFeatureFlags.foundationEnabled;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            foundationOn
                ? ZarFinancialAuthority.reasonFa(
                    ZarFinancialAuthorityKind.unavailable,
                  )
                : 'دفتر حسابداری هنوز آماده نیست.',
          ),
        ),
      );
      return;
    }
    final permissions = _resolveFinancialPermissions();
    if (!permissions.canViewSensitiveFinancial) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('دسترسی به گزارش‌های مالی برای این کاربر مجاز نیست.'),
        ),
      );
      return;
    }
    final mode = await ZarAccountingModePrefs().read(_actorId);
    final quotes = accounting.db.listMarketRateQuotes(widget.businessId);
    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => FinancialReportsHubScreen(
          store: accounting.memoryStore,
          uiMode: mode,
          permissions: permissions,
          shopName: _store.workspaceDisplayName,
          marketQuotes: quotes,
          meltedReportsFa: const ZarMeltedFivePathQueries()
              .project(
                accountingRepo: accounting,
                permissions: permissions,
                workspaceId: widget.businessId,
                actorId: _actorId,
                quotes: quotes,
                scope: ZarAccountingEffectScope.confirmed,
              )
              .reportsFa,
          fxReportsFa: [
            ZarFxProductionConsumers.reports(
              accountingRepo: accounting,
              permissions: permissions,
              workspaceId: widget.businessId,
              actorId: _actorId,
              quotes: quotes,
            ).reportsFa,
            if (ZarAccountingFeatureFlags.fxArConversionSettlementEnabled)
              ZarTx16ProductionConsumers.reports(
                accountingRepo: accounting,
                permissions: permissions,
                workspaceId: widget.businessId,
                actorId: _actorId,
                quotes: quotes,
              ).textFa,
          ].where((s) => s.trim().isNotEmpty && s.trim() != 'ناموجود').join(' · '),
          coinReportsFa: ZarCoinProductionConsumers.reports(
            accountingRepo: accounting,
            permissions: permissions,
            workspaceId: widget.businessId,
            actorId: _actorId,
            quotes: quotes,
          ).reportsFa,
          silverReportsFa: ZarSilverProductionConsumers.reports(
            accountingRepo: accounting,
            permissions: permissions,
            workspaceId: widget.businessId,
            actorId: _actorId,
            quotes: quotes,
          ).reportsFa,
          jewelryReportsFa: ZarJewelryProductionConsumers.reports(
            accountingRepo: accounting,
            permissions: permissions,
            workspaceId: widget.businessId,
            actorId: _actorId,
            quotes: quotes,
          ).reportsFa,
          bankPosCheckReportsFa: _e2hSurfaceAvailable()
              ? ZarE2hProductionConsumers.reports(
            accountingRepo: accounting,
            permissions: permissions,
            workspaceId: widget.businessId,
            actorId: _actorId,
          ).reportsFa
              : null,
          stocktakeObservationsFa:
              ZarAccountingFeatureFlags.stocktakeCaptureEnabled &&
                  permissions.canViewSensitiveFinancial
              ? [
                  for (final row in accounting.listStocktakeObservations())
                    'cutoff ${row.cutoffAt.toIso8601String()} · دفتری ${row.bookQuantity} · شمارش ${row.observedQuantity} · اختلاف ${row.difference} · ${row.cashboxId} · ${row.assetIdentityKey}',
                ].join('\n')
              : null,
        ),
      ),
    );
  }

  Set<ZarBusinessActivity> _activeActivities() {
    // Lab Home walkthrough: foundation builds may override profile for widget
    // defaults without mutating accounting readiness / permissions.
    if (ZarAccountingFeatureFlags.foundationEnabled) {
      return {_labIndustryActivity};
    }
    try {
      final profile = _industryPrefs.profileFor(
        workspaceId: widget.businessId,
        userId: _actorId,
      );
      final acts = profile.activities;
      if (acts.isEmpty) return {ZarBusinessActivity.mixed};
      return acts;
    } on Object {
      return {ZarBusinessActivity.mixed};
    }
  }

  bool _usdOnlyFxWorkspace(Set<ZarBusinessActivity> activities) {
    if (activities.length != 1 ||
        !activities.contains(ZarBusinessActivity.currencyFx)) {
      return false;
    }
    try {
      final raw = _accountingRepo?.db.loadIndustryConfig(widget.businessId);
      if (raw == null) return true;
      final caps = ZarWorkspaceCapabilities.fromMap(raw);
      final fx = [
        for (final a in caps.tradingAssets.identities)
          if (a.key.startsWith('currency:') && a.key != 'currency:TOMAN') a.key,
      ];
      return fx.length <= 1 && (fx.isEmpty || fx.single == 'currency:USD');
    } on Object {
      return true;
    }
  }

  Future<void> _setLabIndustry(ZarBusinessActivity next) async {
    setState(() {
      _labIndustryActivity = next;
      // Reset layout to industry defaults so device walk shows meaningful diffs.
      _homeLayout = ZarHomeWidgetRegistry.defaultLayoutFor(
        activities: {next},
        permissions: _resolveFinancialPermissions(),
      );
    });
    try {
      await _labIndustryPrefs.write(widget.businessId, next);
      final layout = _homeLayout;
      if (layout != null) {
        await _homeLayoutPrefs.write(
          userId: _actorId,
          workspaceId: widget.businessId,
          layout: layout,
        );
      }
    } catch (_) {}
  }

  Widget? _buildP6CustomizableHome({
    required ZarOperationalDashboardProjection dashboard,
    required ZarCashProjection cash,
    required int overdueCount,
  }) {
    if (!ZarAccountingFeatureFlags.foundationEnabled) return null;
    final permissions = _resolveFinancialPermissions();
    final activities = _activeActivities();
    final layout = ZarHomeWidgetRegistry.sanitize(
      _homeLayout,
      activities: activities,
      permissions: permissions,
    );
    final quotes = _accountingRepo?.isReady == true
        ? _accountingRepo!.db.listMarketRateQuotes(widget.businessId)
        : const <ZarMarketRateQuote>[];
    final summaryRead = const ZarFinancialQueries().getFinancialSummary(
      foundationEnabled: ZarAccountingFeatureFlags.foundationEnabled,
      accountingRepo: _accountingRepo,
      permissions: permissions,
      workspaceId: widget.businessId,
      actorId: _actorId,
      cashboxId: _homeActiveCashboxId,
      legacyEntries: _store.cashEntries,
      legacySettlements: _store.settlements,
      legacyAllocations: _store.paymentAllocations,
      marketQuotes: quotes,
    );
    final financialUnavailable = summaryRead.isUnavailable;
    final summary = summaryRead.value;
    final sync = widget.syncStatus?.value;
    final syncWarning =
        sync == ZarCloudSyncStatus.offline || sync == ZarCloudSyncStatus.degraded;

    // Inventory widgets: under foundation, melted and manufactured use distinct
    // canonical projections — never copy melted into manufactured.
    String meltedGoldFa;
    String manufacturedGoldFa;
    String fxFa;
    String coinFa;
    String silverFa;
    if (financialUnavailable) {
      meltedGoldFa = 'ناموجود';
      manufacturedGoldFa = 'ناموجود';
      fxFa = 'ناموجود';
      coinFa = 'ناموجود';
      silverFa = 'ناموجود';
    } else if (summaryRead.authority == ZarFinancialAuthorityKind.canonical) {
      final q = const ZarFinancialQueries();
      if (_accountingRepo != null && _accountingRepo!.isReady) {
        final meltedOnly = activities.length == 1 &&
            activities.contains(ZarBusinessActivity.meltedGold);
        meltedGoldFa = const ZarMeltedFivePathQueries()
            .project(
              accountingRepo: _accountingRepo!,
              permissions: permissions,
              workspaceId: widget.businessId,
              actorId: _actorId,
              cashboxId: _homeActiveCashboxId,
              quotes: _accountingRepo!.db.listMarketRateQuotes(
                widget.businessId,
              ),
              meltedOnlyWorkspace: meltedOnly,
            )
            .dashboardFa;
      } else {
        meltedGoldFa = q
                .projectCanonicalGoldInventorySummary(
                  foundationEnabled: true,
                  accountingRepo: _accountingRepo,
                  permissions: permissions,
                  workspaceId: widget.businessId,
                  actorId: _actorId,
                  cashboxId: _homeActiveCashboxId,
                )
                .value ??
            '—';
      }
      manufacturedGoldFa = q
              .projectCanonicalManufacturedInventorySummary(
                foundationEnabled: true,
                accountingRepo: _accountingRepo,
                permissions: permissions,
                workspaceId: widget.businessId,
                actorId: _actorId,
                cashboxId: _homeActiveCashboxId,
              )
              .value ??
          'ناموجود';
      if (_accountingRepo != null && _accountingRepo!.isReady) {
        final usdOnly = _usdOnlyFxWorkspace(activities);
        final mixed = activities.length > 1 &&
            activities.contains(ZarBusinessActivity.currencyFx);
        fxFa = [
          ZarFxProductionConsumers.home(
            accountingRepo: _accountingRepo!,
            permissions: permissions,
            workspaceId: widget.businessId,
            actorId: _actorId,
            cashboxId: _homeActiveCashboxId,
            quotes: _accountingRepo!.db.listMarketRateQuotes(
              widget.businessId,
            ),
            usdOnlyWorkspace: usdOnly,
            mixedIndustryWorkspace: mixed,
          ).dashboardFa,
          if (ZarAccountingFeatureFlags.fxArConversionSettlementEnabled)
            ZarTx16ProductionConsumers.home(
              accountingRepo: _accountingRepo!,
              permissions: permissions,
              workspaceId: widget.businessId,
              actorId: _actorId,
              cashboxId: _homeActiveCashboxId,
              quotes: _accountingRepo!.db.listMarketRateQuotes(
                widget.businessId,
              ),
            ).textFa,
        ].where((s) => s.trim().isNotEmpty && s.trim() != 'ناموجود').join(' · ');
      } else {
        fxFa = q
                .projectCanonicalFxInventorySummary(
                  foundationEnabled: true,
                  accountingRepo: _accountingRepo,
                  permissions: permissions,
                  workspaceId: widget.businessId,
                  actorId: _actorId,
                  cashboxId: _homeActiveCashboxId,
                )
                .value ??
            '—';
      }
      silverFa = ZarSilverProductionConsumers.home(
        accountingRepo: _accountingRepo!,
        permissions: permissions,
        workspaceId: widget.businessId,
        actorId: _actorId,
        cashboxId: _homeActiveCashboxId,
        quotes: _accountingRepo!.db.listMarketRateQuotes(
          widget.businessId,
        ),
        silverOnlyWorkspace:
            activities.length == 1 &&
            activities.contains(ZarBusinessActivity.silver),
        mixedIndustryWorkspace:
            activities.length > 1 &&
            activities.contains(ZarBusinessActivity.silver),
      ).dashboardFa;
      coinFa = ZarCoinProductionConsumers.home(
        accountingRepo: _accountingRepo!,
        permissions: permissions,
        workspaceId: widget.businessId,
        actorId: _actorId,
        cashboxId: _homeActiveCashboxId,
        quotes: _accountingRepo!.db.listMarketRateQuotes(
          widget.businessId,
        ),
        coinOnlyWorkspace:
            activities.length == 1 &&
            activities.contains(ZarBusinessActivity.coinsBars),
        mixedIndustryWorkspace:
            activities.length > 1 &&
            activities.contains(ZarBusinessActivity.coinsBars),
      ).dashboardFa;
    } else {
      final inventory = const ZarOperationalInventoryProjector().project(
        deals: _store.deals,
        settlements: _store.settlements,
        allocations: _store.paymentAllocations,
      );
      meltedGoldFa = inventory.goldInventory.isEmpty
          ? '—'
          : inventory.goldInventory
              .take(2)
              .map((g) => '${g.grams}g ${g.fineness ?? ''}'.trim())
              .join(' · ');
      // Legacy ops path has no manufactured identity — do not copy melted.
      manufacturedGoldFa = 'ناموجود';
      fxFa = inventory.currencyInventory.isEmpty
          ? '—'
          : inventory.currencyInventory
              .take(2)
              .map((c) => '${c.code} ${c.decimalAmount}')
              .join(' · ');
      coinFa = inventory.coinInventory.isEmpty
          ? '—'
          : inventory.coinInventory
              .take(2)
              .map((c) => '${c.quantity} ${c.displayName}')
              .join(' · ');
      silverFa = inventory.silverInventory.isEmpty
          ? '—'
          : inventory.silverInventory
              .take(2)
              .map((s) => '${s.grams}g ${s.fineness ?? ''}'.trim())
              .join(' · ');
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
          child: ZarExperienceModeToggle(
            mode: _uiMode,
            onChanged: (next) async {
              setState(() => _uiMode = next);
              try {
                await ZarAccountingModePrefs().write(_actorId, next);
              } catch (_) {}
            },
          ),
        ),
        if (financialUnavailable)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: Text(
              summaryRead.reasonFa ??
                  ZarFinancialAuthority.reasonFa(
                    ZarFinancialAuthorityKind.unavailable,
                  ),
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Theme.of(context).colorScheme.error,
                  ),
            ),
          ),
        ZarHomeWidgetDashboard(
          layout: layout,
          values: ZarHomeWidgetValues(
            cashToman: financialUnavailable ? null : summary?.cashToman,
            receivablesToman:
                financialUnavailable ? null : summary?.receivablesToman,
            payablesToman:
                financialUnavailable ? null : summary?.payablesToman,
            pendingDeliveryCount: dashboard.pendingDeliverCount,
            periodProfitToman:
                financialUnavailable ? null : summary?.periodProfitToman,
            bookEquityToman:
                financialUnavailable ? null : summary?.bookEquityToman,
            marketNetWorthToman:
                financialUnavailable ? null : summary?.marketNetWorthToman,
            marketAvailable:
                financialUnavailable ? false : (summary?.marketAvailable ?? false),
            goldEquivalentBookFa:
                financialUnavailable ? null : summary?.goldEquivalentBookFa,
            goldEquivalentMarketFa:
                financialUnavailable ? null : summary?.goldEquivalentMarketFa,
            duesCount: overdueCount,
            syncLabelFa: syncWarning ? 'نیازمند توجه' : 'عادی',
            syncWarning: syncWarning,
            meltedGoldInventoryFa: meltedGoldFa,
            manufacturedGoldInventoryFa: manufacturedGoldFa,
            fxInventoryFa: fxFa,
            coinInventoryFa: coinFa,
            silverInventoryFa: silverFa,
            jewelryCatalogFa: (_accountingRepo != null && _accountingRepo!.isReady)
                ? ZarJewelryProductionConsumers.home(
                    accountingRepo: _accountingRepo!,
                    permissions: permissions,
                    workspaceId: widget.businessId,
                    actorId: _actorId,
                    cashboxId: _homeActiveCashboxId,
                    quotes: _accountingRepo!.db.listMarketRateQuotes(
                      widget.businessId,
                    ),
                  ).dashboardFa
                : '—',
            bankPosCheckFa: _e2hSurfaceAvailable()
                ? ZarE2hProductionConsumers.home(
                    accountingRepo: _accountingRepo!,
                    permissions: permissions,
                    workspaceId: widget.businessId,
                    actorId: _actorId,
                    cashboxId: _homeActiveCashboxId,
                  ).homeFa
                : '—',
            financialUnavailable: financialUnavailable,
          ),
          permissions: permissions,
          activities: activities,
          formatToman: (v) => toPersianNumberText(v.toString()),
          onSaveLayout: (next) async {
            setState(() => _homeLayout = next);
            await _homeLayoutPrefs.write(
              userId: _actorId,
              workspaceId: widget.businessId,
              layout: next,
            );
          },
          onOpenCashbox: () {
            _cashboxTab.value = 0;
            setState(() => _index = 1);
          },
          onOpenDues: _openOverdue,
          onOpenQuickAdd: () => unawaited(_openQuickAdd()),
        ),
      ],
    );
  }

  bool _e2hSurfaceAvailable() {
    if (!ZarAccountingFeatureFlags.bankPosCheckFinancialPostingEnabled) {
      return false;
    }
    if (_accountingRepo == null || !_accountingRepo!.isReady) return false;
    return ZarE2hCoa.isBankReady(_accountingRepo!.memoryStore);
  }

  @override
  Widget build(BuildContext context) {
    if (_loadError != null && !_ready) {
      return Directionality(
        textDirection: TextDirection.rtl,
        child: Scaffold(
          body: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('بارگذاری اطلاعات انجام نشد.'),
                if (_loadError != null) ...[
                  const SizedBox(height: 8),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    child: Text(
                      '$_loadError',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                OutlinedButton(
                  onPressed: _load,
                  child: const Text('تلاش دوباره'),
                ),
              ],
            ),
          ),
        ),
      );
    }
    if (!_ready) {
      return const Scaffold(body: Center(child: CupertinoActivityIndicator()));
    }

    var dashboard = const ZarOperationalDashboardProjector().project(
      allocations: _store.paymentAllocations,
      deals: _store.deals,
      settlements: _store.settlements,
      now: DateTime.now(),
    );
    if (ZarAccountingFeatureFlags.foundationEnabled &&
        _accountingRepo != null &&
        _accountingRepo!.isReady) {
      dashboard = const ZarCanonicalHomeObligationsProjector().overlay(
        ops: dashboard,
        store: _accountingRepo!.memoryStore,
      );
    }
    final recentRecords = dashboard.recentActivities
        .map((item) => _store.recordById(item.id))
        .whereType<AppRecord>()
        .toList(growable: false);
    final pages = [
      PhaseA2HomeScreen(
        records: openObligations,
        personName: _store.personName,
        shopName: zarShopNameOrDefault(_store.workspaceDisplayName),
        onTapRecord: _openRecord,
        onOpenNotifications: _openNotificationCenter,
        onOpenSettings: _openBackup,
        onOpenOverdue: _openOverdue,
        onOpenHistory: () => setState(() => _index = 4),
        onOpenCashbox: () {
          _cashboxTab.value = 0;
          setState(() => _index = 1);
        },
        onOpenCommercialInventory: _openCommercialInventory,
        onOpenSearch: () => setState(() => _index = 4),
        dashboard: dashboard,
        recentRecords: recentRecords,
        onOpenPendingReceive: () =>
            _openPending(ZarSettlementDirection.receive),
        onOpenPendingDeliver: () =>
            _openPending(ZarSettlementDirection.deliver),
        cash: () {
          final read = const ZarFinancialQueries().projectCashbox(
            foundationEnabled: ZarAccountingFeatureFlags.foundationEnabled,
            accountingRepo: _accountingRepo,
            permissions: _resolveFinancialPermissions(),
            workspaceId: widget.businessId,
            actorId: _actorId,
            cashboxId: _homeActiveCashboxId,
            legacyEntries: _store.cashEntries,
            legacySettlements: _store.settlements,
            legacyAllocations: _store.paymentAllocations,
          );
          if (read.isUnavailable) {
            return const ZarCashProjection([], []);
          }
          return read.value!;
        }(),
        customizableHome: _buildP6CustomizableHome(
          dashboard: dashboard,
          cash: () {
            final read = const ZarFinancialQueries().projectCashbox(
              foundationEnabled: ZarAccountingFeatureFlags.foundationEnabled,
              accountingRepo: _accountingRepo,
              permissions: _resolveFinancialPermissions(),
              workspaceId: widget.businessId,
              actorId: _actorId,
              cashboxId: _homeActiveCashboxId,
              legacyEntries: _store.cashEntries,
              legacySettlements: _store.settlements,
              legacyAllocations: _store.paymentAllocations,
            );
            if (read.isUnavailable) {
              return const ZarCashProjection([], []);
            }
            return read.value!;
          }(),
          overdueCount: openObligations
              .where((r) => isRecordOverdueAt(r, DateTime.now()))
              .length,
        ),
        onOpenCommitments: () {
          _cashboxTab.value = 2;
          setState(() => _index = 1);
        },
        unreadCount: openObligations
            .where((record) => !_seenNotificationRecordIds.contains(record.id))
            .length,
      ),
      CashboxScreen(
        store: _store,
        businessId: widget.businessId,
        activeCashboxPrefs: _activeCashboxPrefs,
        onActiveCashboxChanged: (id) {
          if (_homeActiveCashboxId == id) return;
          setState(() => _homeActiveCashboxId = id);
        },
        onOpenRecord: (id) {
          final record = _store.recordById(id);
          if (record != null) _openRecord(record);
        },
        onOpenDailyReport: _openDailyReport,
        onOpenDailyReportForDate: _openDailyReport,
        onOpenFinancialReports: _openFinancialReports,
        tabNotifier: _cashboxTab,
        onReload: _refreshFromServer,
        canonicalCashProjection: () {
          final authority = ZarFinancialAuthority.fromFlags(
            canonicalReady:
                _accountingRepo != null && _accountingRepo!.isReady,
          );
          switch (authority) {
            case ZarFinancialAuthorityKind.canonical:
              return (String cashboxId) {
                final read = const ZarFinancialQueries().projectCashbox(
                  foundationEnabled: true,
                  accountingRepo: _accountingRepo,
                  permissions: _resolveFinancialPermissions(),
                  workspaceId: widget.businessId,
                  actorId: _actorId,
                  cashboxId: cashboxId,
                  legacyEntries: const [],
                  legacySettlements: const [],
                  legacyAllocations: const [],
                );
                if (read.isUnavailable) {
                  return const ZarCashProjection([], []);
                }
                return read.value ?? const ZarCashProjection([], []);
              };
            case ZarFinancialAuthorityKind.unavailable:
              return (String cashboxId) => const ZarCashProjection([], []);
            case ZarFinancialAuthorityKind.legacy:
              return null;
          }
        }(),
        financialUnavailable: _financialPresentationBlocked,
        meltedInventoryFa: (_accountingRepo != null && _accountingRepo!.isReady)
            ? (String cashboxId) {
                return const ZarMeltedFivePathQueries()
                    .project(
                      accountingRepo: _accountingRepo!,
                      permissions: _resolveFinancialPermissions(),
                      workspaceId: widget.businessId,
                      actorId: _actorId,
                      cashboxId: cashboxId,
                    )
                    .inventoryFa;
              }
            : null,
        fxInventoryFa: (_accountingRepo != null && _accountingRepo!.isReady)
            ? (String cashboxId) {
                return [
                  ZarFxProductionConsumers.cashbox(
                    accountingRepo: _accountingRepo!,
                    permissions: _resolveFinancialPermissions(),
                    workspaceId: widget.businessId,
                    actorId: _actorId,
                    cashboxId: cashboxId,
                  ).inventoryFa,
                  if (ZarAccountingFeatureFlags.fxArConversionSettlementEnabled)
                    ZarTx16ProductionConsumers.cashbox(
                      accountingRepo: _accountingRepo!,
                      permissions: _resolveFinancialPermissions(),
                      workspaceId: widget.businessId,
                      actorId: _actorId,
                      cashboxId: cashboxId,
                    ).textFa,
                ].where((s) => s.trim().isNotEmpty && s.trim() != 'ناموجود').join(' · ');
              }
            : null,
        coinCanonicalInventoryFa:
            (_accountingRepo != null && _accountingRepo!.isReady)
            ? (String cashboxId) {
                return ZarCoinProductionConsumers.cashbox(
                  accountingRepo: _accountingRepo!,
                  permissions: _resolveFinancialPermissions(),
                  workspaceId: widget.businessId,
                  actorId: _actorId,
                  cashboxId: cashboxId,
                ).inventoryFa;
              }
            : null,
        silverCanonicalInventoryFa:
            (_accountingRepo != null && _accountingRepo!.isReady)
            ? (String cashboxId) {
                return ZarSilverProductionConsumers.cashbox(
                  accountingRepo: _accountingRepo!,
                  permissions: _resolveFinancialPermissions(),
                  workspaceId: widget.businessId,
                  actorId: _actorId,
                  cashboxId: cashboxId,
                ).inventoryFa;
              }
            : null,
        jewelryCanonicalInventoryFa:
            (_accountingRepo != null && _accountingRepo!.isReady)
            ? (String cashboxId) {
                return ZarJewelryProductionConsumers.cashbox(
                  accountingRepo: _accountingRepo!,
                  permissions: _resolveFinancialPermissions(),
                  workspaceId: widget.businessId,
                  actorId: _actorId,
                  cashboxId: cashboxId,
                ).inventoryFa;
              }
            : null,
        bankPosCheckFa:
            _e2hSurfaceAvailable()
            ? (String cashboxId) {
                return ZarE2hProductionConsumers.cashbox(
                  accountingRepo: _accountingRepo!,
                  permissions: _resolveFinancialPermissions(),
                  workspaceId: widget.businessId,
                  actorId: _actorId,
                  cashboxId: cashboxId,
                ).cashboxFa;
              }
            : null,
        onOpenBankCheck:
            (_e2hSurfaceAvailable() && _financialCommands != null)
            ? () {
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => ZarE2hBankCheckScreen(
                      accountingRepo: _accountingRepo!,
                      commands: _financialCommands!,
                      permissions: _resolveFinancialPermissions(),
                      workspaceId: widget.businessId,
                      actorId: _actorId,
                    ),
                  ),
                );
              }
            : null,
        onOpenObservationalStocktake:
            (ZarAccountingFeatureFlags.stocktakeCaptureEnabled &&
                _accountingRepo != null &&
                _accountingRepo!.isReady)
            ? () {
                showModalBottomSheet<void>(
                  context: context,
                  isScrollControlled: true,
                  builder: (_) => ZarObservationalStocktakeSheet(
                    repo: _accountingRepo!,
                    permissions: _resolveFinancialPermissions(),
                    actorId: _actorId,
                    cashboxId: _homeActiveCashboxId,
                    cutoffAt: DateTime.now().toUtc(),
                    knownCashboxIds: {
                      for (final box in _store.cashboxes) box.id,
                    },
                  ),
                );
              }
            : null,
        onChanged: () {
          if (mounted) setState(() {});
          unawaited(_persistedReminders.reconcileAll(records));
        },
      ),
      CalendarScreen(
        records: records,
        personName: _store.personName,
        onTapRecord: _openRecord,
        onSelectedDateChanged: (date) => _calendarSelectedDate = date,
        onAdd: () =>
            unawaited(_openQuickAdd(initialDate: _calendarSelectedDate)),
      ),
      OperationalPeopleScreen(
        balanceFor: _personBalanceFor,
        financialUnavailable: _financialPresentationBlocked,
        people: _store.activePeople,
        records: records,
        archivedCount: _store.archivedPeople.length,
        onAddPerson: () async {
          await showModalBottomSheet<AppPerson>(
            context: context,
            isScrollControlled: true,
            useSafeArea: true,
            builder: (_) => ConfirmedPersonEditorSheet(
              onSave: _savePersonOrThrow,
              onReload: _refreshFromServer,
            ),
          );
        },
        onOpenPerson: (person) => Navigator.of(
          context,
        ).push(MaterialPageRoute(builder: (_) => _buildPersonDetail(person))),
        onOpenArchive: _openArchive,
        onImportContacts: () => unawaited(_importPersonFromContacts()),
        onExportPeopleList: () => unawaited(_exportPeopleListCsv()),
        onQuickAction: (person, action) {
          switch (action) {
            case PeopleQuickAction.call:
              break;
            case PeopleQuickAction.receive:
              unawaited(
                _openQuickAdd(
                  initialPersonId: person.id,
                  initialOperation: 'دریافت',
                ),
              );
            case PeopleQuickAction.pay:
              unawaited(
                _openQuickAdd(
                  initialPersonId: person.id,
                  initialOperation: 'تحویل',
                ),
              );
            case PeopleQuickAction.settle:
              Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => _buildPersonDetail(person)),
              );
          }
        },
      ),
      OperationalHistoryScreen(
        records: historyRecords,
        personName: _store.personName,
        people: _store.people,
        cashboxes: _store.cashboxes,
        onTapRecord: _openRecord,
      ),
    ];

    final shell = Stack(
      children: [
        Scaffold(
          body: SafeArea(
            child: IndexedStack(index: _index, children: pages),
          ),
          floatingActionButton: _index == 0
              ? FloatingActionButton.extended(
                  key: const ValueKey('home-quick-add-fab'),
                  onPressed: () => unawaited(_openQuickAdd()),
                  backgroundColor:
                      Theme.of(context).colorScheme.primaryContainer,
                  foregroundColor:
                      Theme.of(context).colorScheme.onPrimaryContainer,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                  heroTag: 'home-quick-add',
                  icon: const Icon(CupertinoIcons.add),
                  label: const Text('ثبت سریع'),
                )
              : null,
          floatingActionButtonLocation:
              FloatingActionButtonLocation.startFloat,
          bottomNavigationBar: Material(
            color: Colors.transparent,
            elevation: 0,
            child: ZarGlassPanel(
              borderRadius: 0,
              padding: EdgeInsets.zero,
              child: NavigationBar(
                height: 80,
                selectedIndex: _index.clamp(0, 4),
                onDestinationSelected: (value) =>
                    setState(() => _index = value),
                destinations: const [
                  NavigationDestination(
                    icon: Icon(Icons.home_outlined),
                    selectedIcon: Icon(Icons.home),
                    label: 'خانه',
                  ),
                  NavigationDestination(
                    icon: Icon(Icons.account_balance_wallet_outlined),
                    selectedIcon: Icon(Icons.account_balance_wallet),
                    label: 'صندوق',
                  ),
                  NavigationDestination(
                    icon: Icon(Icons.calendar_month_outlined),
                    selectedIcon: Icon(Icons.calendar_month),
                    label: 'تقویم',
                  ),
                  NavigationDestination(
                    icon: Icon(Icons.group_outlined),
                    selectedIcon: Icon(Icons.group),
                    label: 'اشخاص',
                  ),
                  NavigationDestination(
                    icon: Icon(Icons.history),
                    label: 'تاریخچه',
                  ),
                ],
              ),
            ),
          ),
        ),
        if (_writing)
          const Positioned.fill(
            child: AbsorbPointer(
              child: ColoredBox(
                color: Color(0x11000000),
                child: Align(
                  alignment: Alignment.topCenter,
                  child: SafeArea(
                    child: Padding(
                      padding: EdgeInsets.only(top: 8),
                      child: CupertinoActivityIndicator(radius: 9),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );

    final shopScoped = ZarShopScope(
      shopName: zarShopNameOrDefault(_store.workspaceDisplayName),
      child: shell,
    );
    final statusListenable = widget.syncStatus;
    if (statusListenable == null) return shopScoped;
    return ZarShopScope(
      shopName: zarShopNameOrDefault(_store.workspaceDisplayName),
      child: ValueListenableBuilder<ZarCloudSyncStatus>(
      valueListenable: statusListenable,
      builder: (context, status, _) {
        if (status == ZarCloudSyncStatus.online) return shell;
        final degraded = status == ZarCloudSyncStatus.degraded;
        final message = status == ZarCloudSyncStatus.offline
            ? 'آفلاین — بعداً همگام می‌شود'
            : degraded
            ? 'همگام‌سازی حسابداری ناقص — وضعیت synced نیست'
            : 'در صف همگام‌سازی با سرور';
        final bannerColor = degraded
            ? Theme.of(context).colorScheme.errorContainer
            : Theme.of(context).colorScheme.tertiaryContainer;
        final onBanner = degraded
            ? Theme.of(context).colorScheme.onErrorContainer
            : Theme.of(context).colorScheme.onTertiaryContainer;
        return Column(
          children: [
            Material(
              color: bannerColor,
              child: SafeArea(
                bottom: false,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),
                  child: Row(
                    children: [
                      Icon(
                        degraded
                            ? CupertinoIcons.exclamationmark_triangle
                            : CupertinoIcons.wifi_slash,
                        size: 18,
                        color: onBanner,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          message,
                          style: Theme.of(context).textTheme.bodyMedium
                              ?.copyWith(color: onBanner),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            Expanded(child: shell),
          ],
        );
      },
    ),
    );
  }

  String? _dealAccountingStatus(AppRecord record) {
    final deal = _store.dealById(record.id);
    if (deal == null) return null;
    final status = const ZarCustomerLedgerProjector().accountingStatusForDeal(
      deal: deal,
      settlements: _store.settlements,
      allocations: _store.paymentAllocations,
    );
    return switch (status) {
      ZarCustomerDealAccountingStatus.cancelled => 'لغو شده',
      ZarCustomerDealAccountingStatus.unpriced => 'مبلغ تسویه مشخص نشده',
      ZarCustomerDealAccountingStatus.unsettled => 'تسویه نشده',
      ZarCustomerDealAccountingStatus.partiallySettled => 'بخشی تسویه شده',
      ZarCustomerDealAccountingStatus.settled => 'تسویه شده',
    };
  }
}
