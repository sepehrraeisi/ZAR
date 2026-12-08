import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:shamsi_date/shamsi_date.dart';

import '../../application/zar_backup_manager.dart';
import '../../app_core.dart' show formatJalaliDate, toPersianDigits;
import '../../data/pocketbase/zar_workspace_membership.dart';
import '../../data/zar_domain_repository.dart';
import '../auth/zar_device_attribution_store.dart';
import '../theme/zar_brand.dart';
import 'backup_file_service.dart';

/// Signed-in cloud account shown as a section on the settings screen.
/// Null in local mode — the section disappears entirely.
class ZarAccountSection {
  const ZarAccountSection({
    required this.email,
    required this.onSignOut,
    this.serverUrl,
    this.userId,
    this.loadProfile,
    this.saveProfile,
    this.confirmPassword,
  });

  final String email;
  final String? serverUrl;
  /// Authenticated actor id used for `createdBy` / `completedBy` stamps.
  /// Cloud shells pass the PocketBase user id; local preview may omit it.
  final String? userId;
  final Future<void> Function() onSignOut;
  final Future<ZarUserProfile> Function()? loadProfile;
  final Future<ZarUserProfile> Function({
    required String displayName,
    required String phone,
  })?
  saveProfile;

  /// Re-authenticates the signed-in owner before a destructive restore.
  /// Format completeness of a backup must never replace this check.
  final Future<void> Function(String password)? confirmPassword;
}

class BackupScreen extends StatefulWidget {
  const BackupScreen({
    super.key,
    required this.manager,
    this.files = const PlatformBackupFileService(),
    this.onOpenCoinCatalog,
    this.onOpenCashboxCatalog,
    this.onOpenCurrencyCatalog,
    this.onOpenCommercialInventory,
    this.account,
    this.deviceAttribution,
    this.workspaceMembership,
    this.onSwitchWorkspace,
    this.onWorkspaceRenamed,
  });

  final ZarBackupManager manager;
  final BackupFileService files;
  final VoidCallback? onOpenCoinCatalog;
  final VoidCallback? onOpenCashboxCatalog;
  final VoidCallback? onOpenCurrencyCatalog;
  final VoidCallback? onOpenCommercialInventory;
  final ZarAccountSection? account;

  /// When set, settings show an editable device label for Option B stamps.
  final ZarDeviceAttributionStore? deviceAttribution;
  final ZarWorkspaceMembershipClient? workspaceMembership;
  final Future<void> Function(String workspaceId)? onSwitchWorkspace;
  final ValueChanged<String>? onWorkspaceRenamed;

  @override
  State<BackupScreen> createState() => _BackupScreenState();
}

class _BackupScreenState extends State<BackupScreen> {
  bool _busy = false;
  ZarBackupPreview? _lastExport;
  String? _deviceLabel;
  String? _deviceInstallationId;

  @override
  void initState() {
    super.initState();
    unawaited(_loadDeviceAttribution());
  }

  Future<void> _loadDeviceAttribution() async {
    final store = widget.deviceAttribution;
    if (store == null) return;
    try {
      final ref = await store.current().timeout(const Duration(milliseconds: 800));
      if (!mounted) return;
      setState(() {
        _deviceLabel = ref.label;
        _deviceInstallationId = ref.installationId;
      });
    } catch (_) {
      // Keystore / test hosts may time out; section stays hidden until ready.
    }
  }

  String _fileName(DateTime createdAt) {
    final value = createdAt.toUtc().toIso8601String().replaceAll(':', '-');
    return 'zar-plus-backup-$value.json';
  }

  String _csvFileName(String prefix) {
    final value = DateTime.now().toUtc().toIso8601String().replaceAll(':', '-');
    return 'zar-plus-$prefix-$value.csv';
  }

  Future<void> _export({required bool share}) async {
    await _run(() async {
      final json = await widget.manager.createJson();
      final preview = widget.manager.preview(json);
      final name = _fileName(preview.bundle.generatedAt);
      if (share) {
        await widget.files.shareJson(fileName: name, contents: json);
      } else {
        final saved = await widget.files.saveJson(
          fileName: name,
          contents: json,
        );
        if (!saved) return;
      }
      if (!mounted) return;
      setState(() => _lastExport = preview);
      _message(
        share
            ? 'نسخه پشتیبان آماده اشتراک‌گذاری است.'
            : 'نسخه پشتیبان ذخیره شد.',
      );
    });
  }

  Future<void> _exportCsv({
    required bool share,
    required String Function() build,
    required String prefix,
    required String savedMessage,
    required String shareMessage,
  }) async {
    await _run(() async {
      final csv = build();
      final name = _csvFileName(prefix);
      if (share) {
        await widget.files.shareCsv(fileName: name, contents: csv);
      } else {
        final saved = await widget.files.saveCsv(
          fileName: name,
          contents: csv,
        );
        if (!saved) return;
      }
      if (!mounted) return;
      _message(share ? shareMessage : savedMessage);
    });
  }

  Future<void> _exportPeopleCsv({required bool share}) => _exportCsv(
        share: share,
        build: widget.manager.createPeopleBalanceCsv,
        prefix: 'people-balances',
        savedMessage: 'گزارش CSV ذخیره شد.',
        shareMessage: 'گزارش CSV آماده اشتراک‌گذاری است.',
      );

  Future<void> _exportPeopleListCsv({required bool share}) => _exportCsv(
        share: share,
        build: widget.manager.createPeopleListCsv,
        prefix: 'people-list',
        savedMessage: 'لیست اشخاص CSV ذخیره شد.',
        shareMessage: 'لیست اشخاص CSV آماده اشتراک‌گذاری است.',
      );

  Future<void> _exportDealsListCsv({required bool share}) => _exportCsv(
        share: share,
        build: widget.manager.createDealsListCsv,
        prefix: 'deals-list',
        savedMessage: 'لیست معاملات CSV ذخیره شد.',
        shareMessage: 'لیست معاملات CSV آماده اشتراک‌گذاری است.',
      );

  Future<void> _exportSettlementsListCsv({required bool share}) => _exportCsv(
        share: share,
        build: widget.manager.createSettlementsListCsv,
        prefix: 'settlements-list',
        savedMessage: 'لیست تعهدات CSV ذخیره شد.',
        shareMessage: 'لیست تعهدات CSV آماده اشتراک‌گذاری است.',
      );

  Future<void> _exportCashJournalCsv({required bool share}) => _exportCsv(
        share: share,
        build: widget.manager.createCashJournalCsv,
        prefix: 'cash-journal',
        savedMessage: 'دفتر صندوق CSV ذخیره شد.',
        shareMessage: 'دفتر صندوق CSV آماده اشتراک‌گذاری است.',
      );

  Future<void> _import() async {
    await _run(() async {
      final json = await widget.files.pickJson();
      if (json == null || !mounted) return;
      final preview = widget.manager.preview(json);
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('بررسی نسخه پشتیبان'),
          content: _BackupSummary(preview: preview),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('انصراف'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('جایگزینی و بازیابی'),
            ),
          ],
        ),
      );
      if (confirmed != true) return;
      String? confirmationSecret;
      // Owner re-auth is required for any signed-in restore — including
      // accounting-complete v11. Backup format completeness is not authority.
      if (widget.account != null) {
        confirmationSecret = await _requestRestorePassword();
        if (confirmationSecret == null) return;
        final confirm = widget.account!.confirmPassword;
        if (confirm != null) {
          try {
            await confirm(confirmationSecret);
          } catch (_) {
            if (!mounted) return;
            _message('تأیید هویت ناموفق بود. رمز عبور را بررسی کنید.');
            return;
          }
        }
      }
      await widget.manager.restore(
        preview,
        confirmationSecret: confirmationSecret,
      );
      if (!mounted) return;
      _message('بازیابی کامل شد و یادآوری‌ها بازسازی شدند.');
    });
  }

  Future<String?> _requestRestorePassword() async {
    if (!mounted) return null;
    return showDialog<String>(
      context: context,
      builder: (context) => const _RestorePasswordDialog(),
    );
  }

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
    } on FormatException catch (error) {
      _message(_formatError(error));
    } on ZarCloudRestoreException catch (error) {
      await _showCloudRestoreBlocked(error);
    } on ZarRestoreReminderException {
      _message(
        'اطلاعات بازیابی شد، اما بازسازی اعلان‌ها کامل نشد. برنامه را دوباره باز کنید.',
      );
    } catch (_) {
      _message('عملیات انجام نشد. فایل و دسترسی دستگاه را بررسی کنید.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _formatError(FormatException error) {
    final text = error.message.toString();
    if (text.contains('Unsupported')) {
      return 'نسخه این فایل پشتیبانی نمی‌شود.';
    }
    if (text.contains('different business')) {
      return 'این نسخه پشتیبان مربوط به حساب دیگری است.';
    }
    return 'فایل نسخه پشتیبان معتبر نیست یا اطلاعات ضروری آن ناقص است.';
  }

  Future<void> _showCloudRestoreBlocked(ZarCloudRestoreException error) async {
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        title: const Text('بازیابی ابری متوقف شد'),
        content: Text(error.message),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('متوجه شدم'),
          ),
        ],
      ),
    );
  }

  void _message(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  void _openCsvExports() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) => _CsvExportsPage(
          onExportPeopleBalance: _exportPeopleCsv,
          onExportPeopleList: _exportPeopleListCsv,
          onExportDealsList: _exportDealsListCsv,
          onExportSettlementsList: _exportSettlementsListCsv,
          onExportCashJournal: _exportCashJournalCsv,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final hasCatalogs = widget.onOpenCoinCatalog != null ||
        widget.onOpenCashboxCatalog != null ||
        widget.onOpenCurrencyCatalog != null ||
        widget.onOpenCommercialInventory != null;
    return Scaffold(
      appBar: AppBar(title: const Text('تنظیمات و داده‌ها')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
        children: [
          if (widget.account != null) ...[
            const _SettingsSectionLabel('حساب'),
            _AccountCard(account: widget.account!),
            const SizedBox(height: 20),
          ],
          if (widget.workspaceMembership != null &&
              widget.account?.userId != null) ...[
            const _SettingsSectionLabel('فضای کاری'),
            _MyWorkspacesCard(
              membership: widget.workspaceMembership!,
              onSwitchWorkspace: widget.onSwitchWorkspace,
              onWorkspaceRenamed: widget.onWorkspaceRenamed,
            ),
            const SizedBox(height: 12),
            _MyInvitesCard(
              membership: widget.workspaceMembership!,
              onAcceptedWorkspace: widget.onSwitchWorkspace,
            ),
            const SizedBox(height: 12),
            _WorkspaceMembersCard(
              membership: widget.workspaceMembership!,
              currentUserId: widget.account!.userId!,
            ),
            const SizedBox(height: 12),
            _PeriodLockCard(membership: widget.workspaceMembership!),
            const SizedBox(height: 20),
          ],
          if (widget.deviceAttribution != null &&
              _deviceLabel != null &&
              _deviceInstallationId != null) ...[
            const _SettingsSectionLabel('این دستگاه'),
            _DeviceLabelCard(
              label: _deviceLabel!,
              installationId: _deviceInstallationId!,
              onSave: (next) async {
                await widget.deviceAttribution!.writeLabel(next);
                if (!mounted) return;
                setState(() => _deviceLabel = next);
                _message('نام این دستگاه ذخیره شد.');
              },
            ),
            const SizedBox(height: 20),
          ],
          if (hasCatalogs) ...[
            const _SettingsSectionLabel('فهرست‌ها'),
            _SettingsGroupCard(
              children: [
                if (widget.onOpenCoinCatalog != null)
                  _SettingsNavTile(
                    icon: CupertinoIcons.circle_grid_hex,
                    title: 'انواع سکه',
                    subtitle: 'وزن و عیار سکه‌های فروشگاه',
                    onTap: _busy ? null : widget.onOpenCoinCatalog,
                  ),
                if (widget.onOpenCoinCatalog != null &&
                    (widget.onOpenCashboxCatalog != null ||
                        widget.onOpenCurrencyCatalog != null))
                  const Divider(height: 1),
                if (widget.onOpenCashboxCatalog != null)
                  _SettingsNavTile(
                    icon: CupertinoIcons.money_yen_circle,
                    title: 'صندوق‌ها',
                    subtitle: 'نام‌گذاری، افزودن و بایگانی صندوق‌ها',
                    onTap: _busy ? null : widget.onOpenCashboxCatalog,
                  ),
                if (widget.onOpenCashboxCatalog != null &&
                    widget.onOpenCurrencyCatalog != null)
                  const Divider(height: 1),
                if (widget.onOpenCurrencyCatalog != null)
                  _SettingsNavTile(
                    icon: CupertinoIcons.money_dollar_circle,
                    title: 'ارزها',
                    subtitle: 'کد و مقیاس واحدهای ارزی',
                    onTap: _busy ? null : widget.onOpenCurrencyCatalog,
                  ),
                if (widget.onOpenCommercialInventory != null) ...[
                  if (widget.onOpenCoinCatalog != null ||
                      widget.onOpenCashboxCatalog != null ||
                      widget.onOpenCurrencyCatalog != null)
                    const Divider(height: 1),
                  _SettingsNavTile(
                    icon: CupertinoIcons.square_list,
                    title: 'موقعیت تجاری',
                    subtitle: 'تعهد و موجودی معامله — جدا از صندوق فیزیکی',
                    onTap: _busy ? null : widget.onOpenCommercialInventory,
                  ),
                ],
              ],
            ),
            const SizedBox(height: 20),
          ],
          const _SettingsSectionLabel('پشتیبان و بازیابی'),
          _SettingsGroupCard(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
                child: Text(
                  'نسخه ۱۱ JSON شامل عملیات + حسابداری + صف همگام‌سازی است. '
                  'نسخه ۱۰ و قبل‌تر بکاپ کامل حسابداری نیستند. CSV جایگزین بکاپ نیست.',
                  style: theme.textTheme.bodySmall,
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                child: FilledButton.icon(
                  onPressed: _busy ? null : () => _export(share: false),
                  icon: const Icon(CupertinoIcons.arrow_down_doc),
                  label: const Text('ساخت و ذخیره نسخه پشتیبان'),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: OutlinedButton.icon(
                  onPressed: _busy ? null : () => _export(share: true),
                  icon: const Icon(CupertinoIcons.share),
                  label: const Text('ساخت و اشتراک‌گذاری'),
                ),
              ),
              if (_lastExport != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                  child: _BackupSummary(preview: _lastExport!),
                ),
              const Divider(height: 1),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                child: Text(
                  'بازیابی کل داده‌ها را جایگزین می‌کند؛ ابتدا فایل بررسی می‌شود.',
                  style: theme.textTheme.bodySmall,
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                child: OutlinedButton.icon(
                  onPressed: _busy ? null : _import,
                  icon: const Icon(CupertinoIcons.arrow_up_doc),
                  label: const Text('انتخاب و بررسی فایل پشتیبان'),
                ),
              ),
            ],
          ),
          if (_busy) ...[
            const SizedBox(height: 16),
            const Center(child: CupertinoActivityIndicator()),
          ],
          const SizedBox(height: 20),
          const _SettingsSectionLabel('گزارش‌ها'),
          _SettingsGroupCard(
            children: [
              _SettingsNavTile(
                icon: CupertinoIcons.table,
                title: 'خروجی CSV / Excel',
                subtitle: 'مانده اشخاص، لیست‌ها و دفتر صندوق',
                onTap: _busy ? null : _openCsvExports,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SettingsSectionLabel extends StatelessWidget {
  const _SettingsSectionLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8, right: 4, left: 4),
      child: Text(
        text,
        style: Theme.of(context).textTheme.titleSmall?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
      ),
    );
  }
}

class _SettingsGroupCard extends StatelessWidget {
  const _SettingsGroupCard({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      color: theme.colorScheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: theme.dividerColor),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      ),
    );
  }
}

class _SettingsNavTile extends StatelessWidget {
  const _SettingsNavTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListTile(
      enabled: onTap != null,
      onTap: onTap,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      leading: Icon(icon, color: theme.colorScheme.primary),
      title: Text(title),
      subtitle: Text(subtitle),
      trailing: Icon(
        CupertinoIcons.chevron_left,
        size: 18,
        color: theme.colorScheme.onSurfaceVariant,
      ),
    );
  }
}

class _CsvExportsPage extends StatelessWidget {
  const _CsvExportsPage({
    required this.onExportPeopleBalance,
    required this.onExportPeopleList,
    required this.onExportDealsList,
    required this.onExportSettlementsList,
    required this.onExportCashJournal,
  });

  final Future<void> Function({required bool share}) onExportPeopleBalance;
  final Future<void> Function({required bool share}) onExportPeopleList;
  final Future<void> Function({required bool share}) onExportDealsList;
  final Future<void> Function({required bool share}) onExportSettlementsList;
  final Future<void> Function({required bool share}) onExportCashJournal;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('خروجی CSV / Excel')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
        children: [
          Text(
            'گزارش‌ها فقط برای اکسل و اشتراک هستند و جایگزین نسخهٔ پشتیبان کامل نمی‌شوند. فایل‌ها UTF-8 با BOM هستند.',
            style: theme.textTheme.bodyMedium,
          ),
          const SizedBox(height: 16),
          _CsvReportCard(
            title: 'مانده اشخاص',
            subtitle: 'جمع‌بندی مانده به تفکیک شخص',
            saveLabel: 'ذخیره گزارش مانده اشخاص (CSV)',
            shareLabel: 'اشتراک‌گذاری گزارش CSV',
            onSave: () => onExportPeopleBalance(share: false),
            onShare: () => onExportPeopleBalance(share: true),
          ),
          const SizedBox(height: 12),
          _CsvReportCard(
            title: 'لیست اشخاص',
            subtitle: 'فهرست اشخاص فضای کاری',
            saveLabel: 'ذخیره لیست اشخاص (CSV)',
            shareLabel: 'اشتراک‌گذاری لیست اشخاص',
            onSave: () => onExportPeopleList(share: false),
            onShare: () => onExportPeopleList(share: true),
          ),
          const SizedBox(height: 12),
          _CsvReportCard(
            title: 'لیست معاملات',
            subtitle: 'خرید و فروش ثبت‌شده',
            saveLabel: 'ذخیره لیست معاملات (CSV)',
            shareLabel: 'اشتراک‌گذاری لیست معاملات',
            onSave: () => onExportDealsList(share: false),
            onShare: () => onExportDealsList(share: true),
          ),
          const SizedBox(height: 12),
          _CsvReportCard(
            title: 'لیست تعهدات',
            subtitle: 'دریافت و پرداخت باز و بسته‌شده',
            saveLabel: 'ذخیره لیست تعهدات (CSV)',
            shareLabel: 'اشتراک‌گذاری لیست تعهدات',
            onSave: () => onExportSettlementsList(share: false),
            onShare: () => onExportSettlementsList(share: true),
          ),
          const SizedBox(height: 12),
          _CsvReportCard(
            title: 'دفتر صندوق',
            subtitle: 'ثبت‌های دریافت و پرداخت صندوق',
            saveLabel: 'ذخیره دفتر صندوق (CSV)',
            shareLabel: 'اشتراک‌گذاری دفتر صندوق',
            onSave: () => onExportCashJournal(share: false),
            onShare: () => onExportCashJournal(share: true),
          ),
        ],
      ),
    );
  }
}

class _CsvReportCard extends StatelessWidget {
  const _CsvReportCard({
    required this.title,
    required this.subtitle,
    required this.saveLabel,
    required this.shareLabel,
    required this.onSave,
    required this.onShare,
  });

  final String title;
  final String subtitle;
  final String saveLabel;
  final String shareLabel;
  final VoidCallback onSave;
  final VoidCallback onShare;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return _SettingsGroupCard(
      children: [
        ListTile(
          contentPadding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
          title: Text(title, style: theme.textTheme.titleMedium),
          subtitle: Text(subtitle),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          child: FilledButton.tonalIcon(
            onPressed: onSave,
            icon: const Icon(CupertinoIcons.table),
            label: Text(saveLabel),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
          child: OutlinedButton.icon(
            onPressed: onShare,
            icon: const Icon(CupertinoIcons.share),
            label: Text(shareLabel),
          ),
        ),
      ],
    );
  }
}

class _RestorePasswordDialog extends StatefulWidget {
  const _RestorePasswordDialog();

  @override
  State<_RestorePasswordDialog> createState() => _RestorePasswordDialogState();
}

class _RestorePasswordDialogState extends State<_RestorePasswordDialog> {
  final _controller = TextEditingController();
  bool _showError = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _confirm() {
    if (_controller.text.isEmpty) {
      setState(() => _showError = true);
      return;
    }
    Navigator.pop(context, _controller.text);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('تأیید هویت برای بازیابی'),
    content: TextField(
      controller: _controller,
      autofocus: true,
      obscureText: true,
      autocorrect: false,
      enableSuggestions: false,
      decoration: InputDecoration(
        labelText: 'رمز عبور حساب',
        errorText: _showError ? 'رمز عبور را وارد کنید.' : null,
      ),
      onSubmitted: (_) => _confirm(),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('انصراف'),
      ),
      FilledButton(onPressed: _confirm, child: const Text('تأیید و بازیابی')),
    ],
  );
}

class _DeviceLabelEditDialog extends StatefulWidget {
  const _DeviceLabelEditDialog({required this.initialLabel});

  final String initialLabel;

  @override
  State<_DeviceLabelEditDialog> createState() => _DeviceLabelEditDialogState();
}

class _DeviceLabelEditDialogState extends State<_DeviceLabelEditDialog> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialLabel);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('نام این دستگاه'),
      content: TextField(
        controller: _controller,
        autofocus: true,
        maxLength: 80,
        textInputAction: TextInputAction.done,
        decoration: const InputDecoration(
          labelText: 'برچسب دستگاه',
          helperText:
              'مثلاً ویترین یا انبار — روی ردپای چنددستگاهی دیده می‌شود.',
        ),
        onSubmitted: (value) => Navigator.pop(context, value.trim()),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('انصراف'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, _controller.text.trim()),
          child: const Text('ذخیره'),
        ),
      ],
    );
  }
}

class _DeviceLabelCard extends StatelessWidget {
  const _DeviceLabelCard({
    required this.label,
    required this.installationId,
    required this.onSave,
  });

  final String label;
  final String installationId;
  final Future<void> Function(String label) onSave;

  Future<void> _edit(BuildContext context) async {
    final next = await showDialog<String>(
      context: context,
      builder: (context) => _DeviceLabelEditDialog(initialLabel: label),
    );
    if (next == null || next.isEmpty || next == label) return;
    await onSave(next);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: theme.dividerColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('این دستگاه', style: theme.textTheme.titleMedium),
          const SizedBox(height: 4),
          Text(
            'برچسب برای تشخیص ردپای این گوشی در فضای کاری مشترک.',
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: 12),
          Text(label, style: theme.textTheme.titleSmall),
          const SizedBox(height: 2),
          Directionality(
            textDirection: TextDirection.ltr,
            child: Text(
              installationId,
              style: theme.textTheme.bodySmall,
            ),
          ),
          const SizedBox(height: 14),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(48),
            ),
            onPressed: () => _edit(context),
            icon: const Icon(CupertinoIcons.pencil),
            label: const Text('ویرایش نام دستگاه'),
          ),
        ],
      ),
    );
  }
}

class _AccountCard extends StatefulWidget {
  const _AccountCard({required this.account});

  final ZarAccountSection account;

  @override
  State<_AccountCard> createState() => _AccountCardState();
}

class _AccountCardState extends State<_AccountCard> {
  ZarUserProfile? _profile;
  bool _loadingProfile = false;

  ZarAccountSection get account => widget.account;

  @override
  void initState() {
    super.initState();
    unawaited(_loadProfile());
  }

  Future<void> _loadProfile() async {
    final loader = account.loadProfile;
    if (loader == null) return;
    setState(() => _loadingProfile = true);
    try {
      final profile = await loader();
      if (!mounted) return;
      setState(() {
        _profile = profile;
        _loadingProfile = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loadingProfile = false);
    }
  }

  Future<void> _editProfile() async {
    final saver = account.saveProfile;
    if (saver == null) return;
    final nameController = TextEditingController(
      text: _profile?.displayName ?? '',
    );
    final phoneController = TextEditingController(text: _profile?.phone ?? '');
    final saved = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('ویرایش پروفایل'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameController,
              decoration: const InputDecoration(labelText: 'نام نمایشی'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: phoneController,
              keyboardType: TextInputType.phone,
              textDirection: TextDirection.ltr,
              decoration: const InputDecoration(labelText: 'شماره موبایل'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('انصراف'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('ذخیره'),
          ),
        ],
      ),
    );
    if (saved != true) {
      nameController.dispose();
      phoneController.dispose();
      return;
    }
    try {
      final next = await saver(
        displayName: nameController.text,
        phone: phoneController.text,
      );
      if (!mounted) return;
      setState(() => _profile = next);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('پروفایل ذخیره شد.')),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('ذخیره پروفایل ناموفق بود: $error')),
      );
    } finally {
      nameController.dispose();
      phoneController.dispose();
    }
  }

  Future<void> _confirmSignOut(BuildContext context) async {
    final theme = Theme.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('خروج از حساب'),
        content: Text(
          'از حساب ${account.email} خارج می‌شوید. برای ورود دوباره شماره موبایل (پیامک) یا ایمیل و رمز کافی است.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('انصراف'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: theme.colorScheme.error,
              foregroundColor: theme.colorScheme.onError,
            ),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('خروج'),
          ),
        ],
      ),
    );
    if (confirmed == true) await account.onSignOut();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final label = (_profile?.displayName ?? '').trim().isNotEmpty
        ? _profile!.displayName!.trim()
        : (account.email.trim().isNotEmpty
              ? account.email
              : ((_profile?.phone ?? '').trim().isNotEmpty
                    ? _profile!.phone!.trim()
                    : 'حساب کاربری'));
    final initial = label.isEmpty ? '?' : label.characters.first.toUpperCase();
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: theme.dividerColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            textDirection: TextDirection.rtl,
            children: [
              CircleAvatar(
                radius: 22,
                backgroundColor: theme.colorScheme.primary,
                child: Text(
                  initial,
                  style: TextStyle(
                    color: theme.colorScheme.onPrimary,
                    fontWeight: FontWeight.w700,
                    fontSize: 17,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Directionality(
                      textDirection: TextDirection.ltr,
                      child: Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleSmall,
                      ),
                    ),
                    if (account.email.trim().isNotEmpty &&
                        (_profile?.displayName ?? '').trim().isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Directionality(
                        textDirection: TextDirection.ltr,
                        child: Text(
                          account.email,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall,
                        ),
                      ),
                    ],
                    if ((_profile?.phone ?? '').trim().isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Directionality(
                        textDirection: TextDirection.ltr,
                        child: Text(
                          _profile!.phone!,
                          style: theme.textTheme.bodySmall,
                        ),
                      ),
                    ],
                    if (account.serverUrl != null) ...[
                      const SizedBox(height: 2),
                      Directionality(
                        textDirection: TextDirection.ltr,
                        child: Text(
                          account.serverUrl!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          if (account.saveProfile != null) ...[
            const SizedBox(height: 12),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(48),
              ),
              onPressed: _loadingProfile ? null : _editProfile,
              icon: const Icon(CupertinoIcons.pencil),
              label: const Text('ویرایش پروفایل'),
            ),
          ],
          const SizedBox(height: 10),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(48),
              foregroundColor: theme.colorScheme.error,
              side: BorderSide(color: theme.colorScheme.error),
            ),
            onPressed: () => _confirmSignOut(context),
            icon: const Icon(CupertinoIcons.square_arrow_right),
            label: const Text('خروج از حساب'),
          ),
        ],
      ),
    );
  }
}

class _MyWorkspacesCard extends StatefulWidget {
  const _MyWorkspacesCard({
    required this.membership,
    this.onSwitchWorkspace,
    this.onWorkspaceRenamed,
  });

  final ZarWorkspaceMembershipClient membership;
  final Future<void> Function(String workspaceId)? onSwitchWorkspace;
  final ValueChanged<String>? onWorkspaceRenamed;

  @override
  State<_MyWorkspacesCard> createState() => _MyWorkspacesCardState();
}

class _MyWorkspacesCardState extends State<_MyWorkspacesCard> {
  bool _loading = true;
  List<ZarWorkspaceSummary> _rows = const [];

  @override
  void initState() {
    super.initState();
    unawaited(_refresh());
  }

  Future<void> _refresh() async {
    setState(() => _loading = true);
    try {
      final rows = await widget.membership.listMyWorkspaces();
      if (!mounted) return;
      setState(() {
        _rows = rows;
        _loading = false;
      });
      for (final row in rows) {
        if (row.isActive) {
          final name = row.displayName.trim();
          if (name.isNotEmpty) {
            zarSetActiveShopName(name);
            widget.onWorkspaceRenamed?.call(name);
          }
          break;
        }
      }
    } catch (_) {
      if (!mounted) return;
      setState(() => _loading = false);
    }
  }

  Future<void> _switchTo(ZarWorkspaceSummary row) async {
    if (row.isActive || widget.onSwitchWorkspace == null) return;
    try {
      final id = await widget.membership.switchWorkspace(row.id);
      await widget.onSwitchWorkspace!(id);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('فضای کاری «${row.displayName}» فعال شد.')),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('تعویض فضای کاری ناموفق بود: $error')),
      );
    }
  }

  Future<void> _rename(ZarWorkspaceSummary row) async {
    if (row.role != 'owner') return;
    final controller = TextEditingController(text: row.displayName);
    final next = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('نام فروشگاه / گالری'),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLength: 80,
          textInputAction: TextInputAction.done,
          decoration: const InputDecoration(
            hintText: 'مثلاً گالری طلای مهر',
            counterText: '',
          ),
          onSubmitted: (value) => Navigator.of(dialogContext).pop(value.trim()),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('انصراف'),
          ),
          FilledButton(
            onPressed: () =>
                Navigator.of(dialogContext).pop(controller.text.trim()),
            child: const Text('ذخیره'),
          ),
        ],
      ),
    );
    if (!mounted || next == null) return;
    final trimmed = next.trim();
    if (trimmed.isEmpty || trimmed == row.displayName) return;
    try {
      final updated = await widget.membership.renameWorkspace(
        workspaceId: row.id,
        displayName: trimmed,
      );
      zarSetActiveShopName(updated.displayName);
      widget.onWorkspaceRenamed?.call(updated.displayName);
      await _refresh();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('نام فروشگاه به «${updated.displayName}» تغییر کرد.'),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('تغییر نام انجام نشد: $error')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: theme.dividerColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('فضاهای کاری من', style: theme.textTheme.titleMedium),
          const SizedBox(height: 4),
          Text(
            'نام فروشگاه روی صورتحساب‌ها و اشتراک‌گذاری‌ها دیده می‌شود. فقط مالک می‌تواند آن را عوض کند.',
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: 12),
          if (_loading)
            const Center(child: CupertinoActivityIndicator())
          else if (_rows.isEmpty)
            Text('فضایی یافت نشد.', style: theme.textTheme.bodySmall)
          else
            for (final row in _rows)
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(row.displayName),
                subtitle: Text(
                  row.isActive
                      ? 'فعال · ${row.role == 'owner' ? 'مالک' : 'عضو'}'
                      : (row.role == 'owner' ? 'مالک' : 'عضو'),
                ),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (row.role == 'owner')
                      IconButton(
                        tooltip: 'ویرایش نام فروشگاه',
                        onPressed: () => _rename(row),
                        icon: const Icon(CupertinoIcons.pencil),
                      ),
                    if (row.isActive)
                      const Icon(
                        CupertinoIcons.checkmark_seal_fill,
                        color: Colors.green,
                      )
                    else
                      TextButton(
                        onPressed: () => _switchTo(row),
                        child: const Text('فعال‌سازی'),
                      ),
                  ],
                ),
              ),
        ],
      ),
    );
  }
}

class _MyInvitesCard extends StatefulWidget {
  const _MyInvitesCard({
    required this.membership,
    this.onAcceptedWorkspace,
  });

  final ZarWorkspaceMembershipClient membership;
  final Future<void> Function(String workspaceId)? onAcceptedWorkspace;

  @override
  State<_MyInvitesCard> createState() => _MyInvitesCardState();
}

class _MyInvitesCardState extends State<_MyInvitesCard> {
  bool _loading = true;
  bool _busy = false;
  List<ZarWorkspaceInviteRow> _invites = const [];

  @override
  void initState() {
    super.initState();
    unawaited(_refresh());
  }

  Future<void> _refresh() async {
    setState(() => _loading = true);
    try {
      final invites = await widget.membership.listMyInvites();
      if (!mounted) return;
      setState(() {
        _invites = invites;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loading = false);
    }
  }

  Future<void> _accept(ZarWorkspaceInviteRow invite) async {
    setState(() => _busy = true);
    try {
      final accepted = await widget.membership.acceptInvite(
        inviteId: invite.id,
        expectedEpoch: invite.workspaceEpoch,
      );
      if (widget.onAcceptedWorkspace != null) {
        await widget.onAcceptedWorkspace!(accepted.activeWorkspaceId);
      }
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('پذیرش دعوت ناموفق بود: $error')),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _decline(ZarWorkspaceInviteRow invite) async {
    setState(() => _busy = true);
    try {
      await widget.membership.declineInvite(inviteId: invite.id);
      await _refresh();
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('رد دعوت ناموفق بود: $error')),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (!_loading && _invites.isEmpty) {
      return const SizedBox.shrink();
    }
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: theme.dividerColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('دعوت‌های من', style: theme.textTheme.titleMedium),
          const SizedBox(height: 12),
          if (_loading)
            const Center(child: CupertinoActivityIndicator())
          else
            for (final invite in _invites)
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(invite.workspaceDisplayName ?? 'فضای کاری'),
                subtitle: const Text('در انتظار پذیرفتن'),
                trailing: Wrap(
                  spacing: 4,
                  children: [
                    TextButton(
                      onPressed: _busy ? null : () => _decline(invite),
                      child: const Text('رد'),
                    ),
                    FilledButton(
                      onPressed: _busy ? null : () => _accept(invite),
                      child: const Text('پذیرش'),
                    ),
                  ],
                ),
              ),
        ],
      ),
    );
  }
}

class _WorkspaceMembersCard extends StatefulWidget {
  const _WorkspaceMembersCard({
    required this.membership,
    required this.currentUserId,
  });

  final ZarWorkspaceMembershipClient membership;
  final String currentUserId;

  @override
  State<_WorkspaceMembersCard> createState() => _WorkspaceMembersCardState();
}

class _WorkspaceMembersCardState extends State<_WorkspaceMembersCard> {
  bool _loading = true;
  bool _busy = false;
  bool _actorIsOwner = false;
  int _epoch = 0;
  List<ZarWorkspaceMemberRow> _rows = const [];
  List<ZarWorkspaceInviteRow> _pending = const [];
  List<ZarUserLookupMatch> _matches = const [];
  ZarUserLookupMatch? _selected;
  bool _lookupEmpty = false;
  Timer? _lookupDebounce;
  final _queryController = TextEditingController();

  @override
  void initState() {
    super.initState();
    unawaited(_refresh());
  }

  @override
  void dispose() {
    _lookupDebounce?.cancel();
    _queryController.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    setState(() => _loading = true);
    try {
      final snapshot = await widget.membership.listMembers();
      List<ZarWorkspaceInviteRow> pending = const [];
      Object? pendingError;
      if (snapshot.actorIsOwner) {
        try {
          pending = await widget.membership.listPendingInvites();
        } catch (error) {
          // Members list must still render if invites endpoint fails.
          pendingError = error;
        }
      }
      if (!mounted) return;
      setState(() {
        _actorIsOwner = snapshot.actorIsOwner;
        _epoch = snapshot.epoch;
        _rows = snapshot.members;
        _pending = pending;
        _loading = false;
      });
      if (pendingError != null) {
        _snack('بارگذاری دعوت‌ها ناموفق بود: $pendingError');
      }
    } catch (error) {
      if (!mounted) return;
      setState(() => _loading = false);
      _snack('بارگذاری اعضا ناموفق بود: $error');
    }
  }

  void _snack(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  void _onQueryChanged(String value) {
    _lookupDebounce?.cancel();
    final q = value.trim();
    setState(() {
      _selected = null;
      _matches = const [];
      _lookupEmpty = false;
    });
    final looksEmail = q.contains('@') && q.contains('.');
    final digits = q.replaceAll(RegExp(r'[^\d]'), '');
    if (!looksEmail && digits.length < 10) return;
    _lookupDebounce = Timer(const Duration(milliseconds: 350), () {
      unawaited(_runLookup(q));
    });
  }

  Future<void> _runLookup(String q) async {
    try {
      final matches = await widget.membership.lookupUsers(q);
      if (!mounted || _queryController.text.trim() != q) return;
      setState(() {
        _matches = matches;
        _lookupEmpty = matches.isEmpty;
      });
    } catch (error) {
      if (!mounted) return;
      _snack('جستجو ناموفق بود: $error');
    }
  }

  Future<void> _sendInvite() async {
    final selected = _selected;
    if (selected == null) {
      _snack('ابتدا یک کاربر را از پیشنهادها انتخاب کنید.');
      return;
    }
    setState(() => _busy = true);
    try {
      await widget.membership.createInvite(inviteeUserId: selected.userId);
      if (!mounted) return;
      _queryController.clear();
      setState(() {
        _selected = null;
        _matches = const [];
        _lookupEmpty = false;
      });
      await _refresh();
      _snack('دعوت ارسال شد — در انتظار پذیرش.');
    } catch (error) {
      _snack('ارسال دعوت ناموفق بود: $error');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _removeMember(ZarWorkspaceMemberRow row) async {
    if (row.userId == widget.currentUserId) {
      _snack('نمی‌توانید خودتان را حذف کنید.');
      return;
    }
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('لغو دسترسی عضو'),
        content: Text(
          row.email == null
              ? 'دسترسی این عضو لغو شود؟'
              : 'دسترسی ${row.email} لغو شود؟',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('انصراف'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('لغو دسترسی'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    setState(() => _busy = true);
    try {
      final nextEpoch = await widget.membership.removeMember(
        userId: row.userId,
        expectedEpoch: _epoch,
      );
      if (!mounted) return;
      setState(() => _epoch = nextEpoch);
      await _refresh();
      _snack('دسترسی عضو لغو شد.');
    } catch (error) {
      _snack('لغو دسترسی ناموفق بود: $error');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: theme.dividerColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('اعضای فضای کاری', style: theme.textTheme.titleMedium),
          const SizedBox(height: 4),
          Text(
            _actorIsOwner
                ? 'کاربر ثبت‌نام‌شده را جستجو کنید، با تیک سبز تأیید کنید، سپس دعوت بفرستید.'
                : 'لیست اعضا فقط برای مشاهده است.',
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: 12),
          if (_loading)
            const Center(child: CupertinoActivityIndicator())
          else ...[
            for (final row in _rows)
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(
                  (row.displayName ?? '').trim().isNotEmpty
                      ? row.displayName!
                      : (row.email ?? row.userId),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                subtitle: Directionality(
                  textDirection: TextDirection.ltr,
                  child: Text(
                    [
                      if (row.email != null) row.email!,
                      row.isOwner ? 'مالک' : 'عضو',
                    ].join(' · '),
                  ),
                ),
                trailing: _actorIsOwner &&
                        !row.isOwner &&
                        row.userId != widget.currentUserId
                    ? IconButton(
                        tooltip: 'لغو دسترسی',
                        onPressed: _busy ? null : () => _removeMember(row),
                        icon: const Icon(CupertinoIcons.person_badge_minus),
                      )
                    : null,
              ),
            if (_pending.isNotEmpty) ...[
              const Divider(height: 24),
              Text('دعوت‌های در انتظار', style: theme.textTheme.titleSmall),
              for (final invite in _pending)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(
                    invite.inviteeDisplayName ??
                        invite.inviteeEmail ??
                        invite.inviteeUserId,
                  ),
                  subtitle: const Text('در انتظار پذیرفتن'),
                  trailing: IconButton(
                    tooltip: 'لغو دعوت',
                    onPressed: _busy
                        ? null
                        : () async {
                            setState(() => _busy = true);
                            try {
                              await widget.membership.cancelInvite(
                                inviteId: invite.id,
                              );
                              await _refresh();
                              _snack('دعوت لغو شد.');
                            } catch (error) {
                              _snack('لغو دعوت ناموفق بود: $error');
                            } finally {
                              if (mounted) setState(() => _busy = false);
                            }
                          },
                    icon: const Icon(CupertinoIcons.xmark_circle),
                  ),
                ),
            ],
          ],
          if (_actorIsOwner) ...[
            const SizedBox(height: 8),
            TextField(
              controller: _queryController,
              enabled: !_busy,
              textInputAction: TextInputAction.search,
              decoration: const InputDecoration(
                labelText: 'ایمیل کامل یا موبایل کامل',
                helperText: 'برای حفظ حریم، جستجوی ناقص پشتیبانی نمی‌شود',
              ),
              onChanged: _onQueryChanged,
            ),
            if (_matches.isNotEmpty) ...[
              const SizedBox(height: 8),
              for (final match in _matches)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(
                    _selected?.userId == match.userId
                        ? CupertinoIcons.checkmark_seal_fill
                        : CupertinoIcons.person_crop_circle,
                    color: _selected?.userId == match.userId
                        ? Colors.green
                        : null,
                  ),
                  title: Text(match.primaryLabel),
                  subtitle: Directionality(
                    textDirection: TextDirection.ltr,
                    child: Text(
                      [
                        if ((match.email ?? '').trim().isNotEmpty) match.email!,
                        if ((match.phone ?? '').trim().isNotEmpty) match.phone!,
                      ].join(' · '),
                    ),
                  ),
                  onTap: () => setState(() => _selected = match),
                ),
            ],
            if (_lookupEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  'کاربری یافت نشد. ایمیل/موبایل کامل بزنید؛ طرف باید قبلاً ثبت‌نام کرده باشد.',
                  style: theme.textTheme.bodySmall,
                ),
              ),
            if (_selected != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Row(
                  children: [
                    const Icon(
                      CupertinoIcons.checkmark_seal_fill,
                      color: Colors.green,
                      size: 18,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'انتخاب شد: ${_selected!.primaryLabel}',
                        style: theme.textTheme.bodySmall,
                      ),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 10),
            FilledButton.icon(
              onPressed: _busy || _selected == null ? null : _sendInvite,
              icon: const Icon(CupertinoIcons.person_badge_plus),
              label: const Text('ارسال دعوت'),
            ),
          ],
        ],
      ),
    );
  }
}

class _BackupSummary extends StatelessWidget {
  const _BackupSummary({required this.preview});

  final ZarBackupPreview preview;

  @override
  Widget build(BuildContext context) {
    final bundle = preview.bundle;
    final local = bundle.generatedAt.toLocal();
    final jalali = Jalali.fromDateTime(local);
    final time =
        '${toPersianDigits(local.hour.toString().padLeft(2, '0'))}:'
        '${toPersianDigits(local.minute.toString().padLeft(2, '0'))}';
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('نسخه قالب: ${toPersianDigits(bundle.exportVersion.toString())}'),
        Text(
          preview.accountingComplete
              ? 'حسابداری: کامل (رویداد، دفتر، بهای تمام‌شده، تعهد، outbox)'
              : 'حسابداری: ناقص — بکاپ کامل حسابداری نیست',
        ),
        if (preview.compatibilityNote != null)
          Text(preview.compatibilityNote!),
        Text(
          'صف همگام‌سازی pending: ${toPersianDigits(preview.pendingOutboxCount.toString())}',
        ),
        Text('زمان ساخت: ${formatJalaliDate(jalali)}، $time'),
        Text('افراد: ${toPersianDigits(preview.peopleCount.toString())}'),
        Text(
          'افراد بایگانی‌شده: ${toPersianDigits(preview.archivedPeopleCount.toString())}',
        ),
        Text('خرید و فروش: ${toPersianDigits(preview.dealCount.toString())}'),
        Text(
          'دریافت و پرداخت: ${toPersianDigits(preview.settlementCount.toString())}',
        ),
        Text(
          'انواع ارز: ${toPersianDigits(preview.currencyTypeCount.toString())}',
        ),
        Text(
          'تسویه‌های دارای یادآوری: ${toPersianDigits(preview.settlementReminderCount.toString())} '
          '(${toPersianDigits(preview.reminderRuleCount.toString())} یادآوری)',
        ),
      ],
    );
  }
}

class _PeriodLockCard extends StatefulWidget {
  const _PeriodLockCard({required this.membership});

  final ZarWorkspaceMembershipClient membership;

  @override
  State<_PeriodLockCard> createState() => _PeriodLockCardState();
}

class _PeriodLockCardState extends State<_PeriodLockCard> {
  bool _owner = false;
  bool _loading = true;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    unawaited(_refresh());
  }

  Future<void> _refresh() async {
    try {
      final snap = await widget.membership.listMembers();
      if (!mounted) return;
      setState(() {
        _owner = snap.actorIsOwner;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _owner = false;
        _loading = false;
      });
    }
  }

  Future<void> _lock() async {
    final now = DateTime.now().toUtc();
    final start = DateTime.utc(now.year, now.month - 1, 1);
    final end = DateTime.utc(now.year, now.month, 1)
        .subtract(const Duration(milliseconds: 1));
    final labelController = TextEditingController(
      text: 'قفل ${start.year}-${start.month.toString().padLeft(2, '0')}',
    );
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('قفل دوره'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'بعد از قفل، ثبت یا تغییر سند در این بازه فقط با برگشت '
              '(نه ویرایش) ممکن است. باز کردن قفل از داخل برنامه نیست.',
            ),
            const SizedBox(height: 12),
            TextField(
              controller: labelController,
              decoration: const InputDecoration(labelText: 'عنوان دوره'),
            ),
            const SizedBox(height: 8),
            Text(
              'از ${start.toIso8601String().substring(0, 10)} تا '
              '${end.toIso8601String().substring(0, 10)} (ماه قبل UTC)',
              style: Theme.of(ctx).textTheme.bodySmall,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('انصراف'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('قفل کن'),
          ),
        ],
      ),
    );
    final label = labelController.text.trim();
    labelController.dispose();
    if (confirmed != true || label.isEmpty || !mounted) return;
    setState(() => _busy = true);
    try {
      await widget.membership.lockPeriod(
        workspaceId: widget.membership.workspaceId,
        label: label,
        startsAt: start,
        endsAt: end,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('دوره قفل شد.')),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('قفل دوره ناموفق بود: $error')),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading || !_owner) return const SizedBox.shrink();
    return Card(
      margin: EdgeInsets.zero,
      child: ListTile(
        leading: const Icon(CupertinoIcons.lock_fill),
        title: const Text('قفل دوره'),
        subtitle: const Text(
          'بستن بازهٔ زمانی؛ فقط مالک. اصلاح بعدی فقط با برگشت.',
        ),
        trailing: _busy
            ? const SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : const Icon(CupertinoIcons.chevron_left),
        onTap: _busy ? null : _lock,
      ),
    );
  }
}
