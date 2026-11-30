import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:shamsi_date/shamsi_date.dart';

import '../../application/zar_backup_manager.dart';
import '../../app_core.dart' show formatJalaliDate, toPersianDigits;
import '../../data/pocketbase/zar_workspace_membership.dart';
import '../../data/zar_domain_repository.dart';
import '../auth/zar_device_attribution_store.dart';
import 'backup_file_service.dart';

/// Signed-in cloud account shown as a section on the settings screen.
/// Null in local mode — the section disappears entirely.
class ZarAccountSection {
  const ZarAccountSection({
    required this.email,
    required this.onSignOut,
    this.serverUrl,
    this.userId,
  });

  final String email;
  final String? serverUrl;
  /// Authenticated actor id used for `createdBy` / `completedBy` stamps.
  /// Cloud shells pass the PocketBase user id; local preview may omit it.
  final String? userId;
  final Future<void> Function() onSignOut;
}

class BackupScreen extends StatefulWidget {
  const BackupScreen({
    super.key,
    required this.manager,
    this.files = const PlatformBackupFileService(),
    this.onOpenCoinCatalog,
    this.onOpenCurrencyCatalog,
    this.account,
    this.deviceAttribution,
    this.workspaceMembership,
  });

  final ZarBackupManager manager;
  final BackupFileService files;
  final VoidCallback? onOpenCoinCatalog;
  final VoidCallback? onOpenCurrencyCatalog;
  final ZarAccountSection? account;

  /// When set, settings show an editable device label for Option B stamps.
  final ZarDeviceAttributionStore? deviceAttribution;
  final ZarWorkspaceMembershipClient? workspaceMembership;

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
      if (widget.account != null) {
        confirmationSecret = await _requestRestorePassword();
        if (confirmationSecret == null) return;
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('پشتیبان‌گیری و داده‌ها')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          if (widget.account != null) ...[
            _AccountCard(account: widget.account!),
            const Divider(height: 40),
          ],
          if (widget.workspaceMembership != null &&
              widget.account?.userId != null) ...[
            _WorkspaceMembersCard(
              membership: widget.workspaceMembership!,
              currentUserId: widget.account!.userId!,
            ),
            const Divider(height: 40),
          ],
          if (widget.deviceAttribution != null &&
              _deviceLabel != null &&
              _deviceInstallationId != null) ...[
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
            const Divider(height: 40),
          ],
          Text(
            'نسخه پشتیبان کامل',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 8),
          const Text(
            'افراد، معاملات طلا، سکه و ارز، دریافت و پرداخت، صندوق، وضعیت بایگانی و برنامه‌های یادآوری در فایل JSON نسخه ۸ نگهداری می‌شوند. فایل‌های نسخه ۲ تا ۷ همچنان قابل بازیابی هستند.',
          ),
          const SizedBox(height: 20),
          if (widget.onOpenCoinCatalog != null ||
              widget.onOpenCurrencyCatalog != null) ...[
            Row(
              children: [
                if (widget.onOpenCoinCatalog != null)
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _busy ? null : widget.onOpenCoinCatalog,
                      icon: const Icon(CupertinoIcons.circle_grid_hex),
                      label: const Text('مدیریت انواع سکه'),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size.fromHeight(54),
                      ),
                    ),
                  ),
                if (widget.onOpenCoinCatalog != null &&
                    widget.onOpenCurrencyCatalog != null)
                  const SizedBox(width: 12),
                if (widget.onOpenCurrencyCatalog != null)
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _busy ? null : widget.onOpenCurrencyCatalog,
                      icon: const Icon(CupertinoIcons.money_dollar_circle),
                      label: const Text('مدیریت ارزها'),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size.fromHeight(54),
                      ),
                    ),
                  ),
              ],
            ),
            const Divider(height: 40),
          ],
          FilledButton.icon(
            onPressed: _busy ? null : () => _export(share: false),
            icon: const Icon(CupertinoIcons.arrow_down_doc),
            label: const Text('ساخت و ذخیره نسخه پشتیبان'),
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: _busy ? null : () => _export(share: true),
            icon: const Icon(CupertinoIcons.share),
            label: const Text('ساخت و اشتراک‌گذاری'),
          ),
          if (_lastExport != null) ...[
            const SizedBox(height: 18),
            _BackupSummary(preview: _lastExport!),
          ],
          const Divider(height: 40),
          Text(
            'بازیابی اطلاعات',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 8),
          const Text(
            'فایل ابتدا بدون تغییر اطلاعات بررسی می‌شود. پس از نمایش خلاصه و تأیید شما، داده‌های فعلی به‌طور کامل جایگزین می‌شوند.',
          ),
          const SizedBox(height: 16),
          OutlinedButton.icon(
            onPressed: _busy ? null : _import,
            icon: const Icon(CupertinoIcons.arrow_up_doc),
            label: const Text('انتخاب و بررسی فایل پشتیبان'),
          ),
          if (_busy) ...[
            const SizedBox(height: 20),
            const Center(child: CupertinoActivityIndicator()),
          ],
          const Divider(height: 40),
          Text(
            'خروجی CSV مانده اشخاص',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 8),
          const Text(
            'CSV فقط برای گزارش است و برای بازیابی کامل استفاده نمی‌شود. فایل با کدگذاری UTF-8 و BOM برای باز شدن درست در Excel ساخته می‌شود.',
          ),
          const SizedBox(height: 16),
          FilledButton.tonalIcon(
            onPressed: _busy ? null : () => _exportPeopleCsv(share: false),
            icon: const Icon(CupertinoIcons.table),
            label: const Text('ذخیره گزارش مانده اشخاص (CSV)'),
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: _busy ? null : () => _exportPeopleCsv(share: true),
            icon: const Icon(CupertinoIcons.share),
            label: const Text('اشتراک‌گذاری گزارش CSV'),
          ),
          const SizedBox(height: 18),
          Text(
            'لیست اشخاص، معاملات، تعهدات و صندوق',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          FilledButton.tonalIcon(
            onPressed: _busy ? null : () => _exportPeopleListCsv(share: false),
            icon: const Icon(CupertinoIcons.person_2),
            label: const Text('ذخیره لیست اشخاص (CSV)'),
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: _busy ? null : () => _exportPeopleListCsv(share: true),
            icon: const Icon(CupertinoIcons.share),
            label: const Text('اشتراک‌گذاری لیست اشخاص'),
          ),
          const SizedBox(height: 10),
          FilledButton.tonalIcon(
            onPressed: _busy ? null : () => _exportDealsListCsv(share: false),
            icon: const Icon(CupertinoIcons.arrow_right_arrow_left),
            label: const Text('ذخیره لیست معاملات (CSV)'),
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: _busy ? null : () => _exportDealsListCsv(share: true),
            icon: const Icon(CupertinoIcons.share),
            label: const Text('اشتراک‌گذاری لیست معاملات'),
          ),
          const SizedBox(height: 10),
          FilledButton.tonalIcon(
            onPressed:
                _busy ? null : () => _exportSettlementsListCsv(share: false),
            icon: const Icon(CupertinoIcons.calendar),
            label: const Text('ذخیره لیست تعهدات (CSV)'),
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed:
                _busy ? null : () => _exportSettlementsListCsv(share: true),
            icon: const Icon(CupertinoIcons.share),
            label: const Text('اشتراک‌گذاری لیست تعهدات'),
          ),
          const SizedBox(height: 10),
          FilledButton.tonalIcon(
            onPressed: _busy ? null : () => _exportCashJournalCsv(share: false),
            icon: const Icon(CupertinoIcons.money_dollar),
            label: const Text('ذخیره دفتر صندوق (CSV)'),
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: _busy ? null : () => _exportCashJournalCsv(share: true),
            icon: const Icon(CupertinoIcons.share),
            label: const Text('اشتراک‌گذاری دفتر صندوق'),
          ),
        ],
      ),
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

class _AccountCard extends StatelessWidget {
  const _AccountCard({required this.account});

  final ZarAccountSection account;

  Future<void> _confirmSignOut(BuildContext context) async {
    final theme = Theme.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('خروج از حساب'),
        content: Text(
          'از حساب ${account.email} خارج می‌شوید. برای ورود دوباره به ایمیل و رمز عبور نیاز دارید.',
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
    final initial = account.email.isEmpty
        ? '?'
        : account.email.characters.first.toUpperCase();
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
                        account.email,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleSmall,
                      ),
                    ),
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
          const SizedBox(height: 14),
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
  final _emailController = TextEditingController();

  @override
  void initState() {
    super.initState();
    unawaited(_refresh());
  }

  @override
  void dispose() {
    _emailController.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    setState(() => _loading = true);
    try {
      final snapshot = await widget.membership.listMembers();
      if (!mounted) return;
      setState(() {
        _actorIsOwner = snapshot.actorIsOwner;
        _epoch = snapshot.epoch;
        _rows = snapshot.members;
        _loading = false;
      });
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

  Future<void> _addMember() async {
    final email = _emailController.text.trim();
    if (email.isEmpty) {
      _snack('ایمیل عضو را وارد کنید.');
      return;
    }
    setState(() => _busy = true);
    try {
      final nextEpoch = await widget.membership.addMemberByEmail(
        email: email,
        expectedEpoch: _epoch,
      );
      if (!mounted) return;
      _emailController.clear();
      setState(() => _epoch = nextEpoch);
      await _refresh();
      _snack('عضو اضافه شد.');
    } catch (error) {
      _snack('افزودن عضو ناموفق بود: $error');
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
                ? 'فقط مالک می‌تواند کاربر ثبت‌نام‌شده را با ایمیل اضافه یا لغو کند.'
                : 'لیست اعضا فقط برای مشاهده است.',
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: 12),
          if (_loading)
            const Center(child: CupertinoActivityIndicator())
          else
            ...[
              for (final row in _rows)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Directionality(
                    textDirection: TextDirection.ltr,
                    child: Text(
                      row.email ?? row.userId,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  subtitle: Text(
                    row.isOwner ? 'مالک' : 'عضو',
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
            ],
          if (_actorIsOwner) ...[
            const SizedBox(height: 8),
            TextField(
              controller: _emailController,
              enabled: !_busy,
              keyboardType: TextInputType.emailAddress,
              textInputAction: TextInputAction.done,
              decoration: const InputDecoration(
                labelText: 'ایمیل کاربر ثبت‌نام‌شده',
              ),
              onSubmitted: (_) => _addMember(),
            ),
            const SizedBox(height: 10),
            FilledButton.icon(
              onPressed: _busy ? null : _addMember,
              icon: const Icon(CupertinoIcons.person_badge_plus),
              label: const Text('افزودن عضو'),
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
