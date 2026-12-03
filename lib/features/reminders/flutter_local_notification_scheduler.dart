import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter/services.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import 'native_notification_capacity.dart';
import '../notifications/notification_permission.dart';
import 'reminder_model.dart';
import 'reminder_scheduler.dart';

class _NativeReminderSpec {
  const _NativeReminderSpec({
    required this.recordId,
    required this.dueAt,
    required this.plan,
    required this.title,
    required this.body,
  });

  final String recordId;
  final DateTime dueAt;
  final ReminderPlan plan;
  final String title;
  final String body;
}

class _NativeScheduledReminder {
  const _NativeScheduledReminder({required this.spec, required this.fireAt});

  final _NativeReminderSpec spec;
  final DateTime fireAt;
}

/// Native iOS/Android implementation of [ReminderScheduler].
///
/// Permission prompts are intentionally deferred: [initialize] never asks for
/// notification permission. The UI must call [requestPermission] only after an
/// explicit user action such as «فعال‌کردن اعلان‌ها».
class FlutterLocalNotificationScheduler implements ReminderScheduler {
  FlutterLocalNotificationScheduler({
    FlutterLocalNotificationsPlugin? plugin,
    this.timeZoneName = 'Asia/Tehran',
    bool enabled = true,
    bool playSound = true,
    bool enableVibration = true,
    bool persistentAlarm = false,
    this.onRecordTapped,
    this.capacityPolicy = const NativeNotificationCapacityPolicy(),
  }) : _plugin = plugin ?? FlutterLocalNotificationsPlugin(),
       _enabled = enabled,
       _playSound = playSound,
       _enableVibration = enableVibration,
       _persistentAlarm = persistentAlarm;

  // Android channel sound/vibration are immutable after channel creation.
  // One versioned channel per complete preference profile; old channels are
  // retained, and no system permission or user setting is changed here.
  static String androidChannelId({
    required bool alarm,
    required bool sound,
    required bool vibration,
  }) =>
      'zar_reminders_v2_${alarm ? 'alarm' : 'normal'}_${sound ? 'sound' : 'silent'}_${vibration ? 'vibrate' : 'quiet'}';
  static const _channelName = 'یادآوری‌های تایتان گلد';
  static const _channelDescription = 'یادآوری پرداخت، دریافت و تعهدات کاری';
  static const _payloadPrefix = 'zar-record:';
  static const _permissionChannel = MethodChannel(
    'zarplus/notification_permission',
  );

  final FlutterLocalNotificationsPlugin _plugin;
  final String timeZoneName;
  final ValueChanged<String>? onRecordTapped;
  final NativeNotificationCapacityPolicy capacityPolicy;
  final Map<String, _NativeReminderSpec> _specs = {};

  bool _enabled;
  bool _playSound;
  bool _enableVibration;
  bool _persistentAlarm;
  bool _initialized = false;
  Future<void>? _initializing;
  Future<void> _operations = Future<void>.value();
  late tz.Location _location;

  // Native pending-list reads and cancel/schedule writes must not interleave.
  // A later completion must always win over an earlier reschedule.
  Future<void> _serial(Future<void> Function() action) {
    final result = _operations.then((_) => action());
    _operations = result.then<void>(
      (_) {},
      onError: (Object _, StackTrace __) {},
    );
    return result;
  }

  bool get initialized => _initialized;
  bool get enabled => _enabled;
  bool get playSound => _playSound;
  bool get enableVibration => _enableVibration;
  bool get persistentAlarm => _persistentAlarm;
  bool get _isIos => !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;

  Future<void> configure({
    required bool enabled,
    required bool playSound,
    required bool enableVibration,
    bool persistentAlarm = false,
  }) => _serial(() async {
    _enabled = enabled;
    _playSound = playSound;
    _enableVibration = enableVibration;
    _persistentAlarm = persistentAlarm;
    if (kIsWeb) return;
    await initialize();

    if (!_enabled) {
      await _cancelAllNative();
      return;
    }

    if (_isIos) {
      await _rebuildIosQueue();
      return;
    }

    final specs = List<_NativeReminderSpec>.from(_specs.values);
    // A startup rebuild must not dismiss an already-delivered, still-actionable
    // persistent notification. Content replacements reconcile those separately.
    await _plugin.cancelAllPendingNotifications();
    for (final spec in specs) {
      await _scheduleSpec(spec);
    }
  });

  Future<void> initialize() {
    if (_initialized || kIsWeb) return Future<void>.value();
    return _initializing ??= _initialize().whenComplete(
      () => _initializing = null,
    );
  }

  Future<void> _initialize() async {
    tzdata.initializeTimeZones();
    _location = tz.getLocation(timeZoneName);

    const android = AndroidInitializationSettings('ic_stat_zar');
    const ios = IOSInitializationSettings(
      requestAlertPermission: false,
      requestBadgePermission: false,
      requestSoundPermission: false,
    );
    const windows = WindowsInitializationSettings(
      appName: 'تایتان گلد',
      appUserModelId: 'Com.ZarPlus.App',
      guid: '0268d312-ca76-40ba-8c3d-ce0bb0b99407',
    );

    await _plugin.initialize(
      settings: const InitializationSettings(
        android: android,
        iOS: ios,
        windows: windows,
      ),
      onDidReceiveNotificationResponse: (response) async {
        final recordId = _recordIdFromPayload(response.payload);
        if (response.id != null) {
          await _plugin.cancel(id: response.id!);
          if (defaultTargetPlatform == TargetPlatform.android &&
              recordId != null) {
            await _plugin.cancel(
              id: response.id!,
              tag: '$_payloadPrefix$recordId',
            );
          }
        }
        if (recordId != null) onRecordTapped?.call(recordId);
      },
    );
    _initialized = true;
  }

  Future<bool> requestPermission() async {
    if (kIsWeb) return false;
    await initialize();

    final ios = _plugin
        .resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin
        >();
    if (ios != null) {
      final result =
          await ios.requestPermissions(
            alert: true,
            badge: true,
            sound: _playSound,
          ) ??
          false;
      final state = await readPermissionState();
      return state.isGranted ||
          (state.status == ZarNotificationPermissionStatus.unsupported &&
              result);
    }

    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    if (android != null) {
      final result = await android.requestNotificationsPermission() ?? false;
      // The native adapter records only that a request was attempted. The
      // authoritative state is read again from Android below; it is never
      // inferred from a cached Dart boolean.
      try {
        await _permissionChannel.invokeMethod<void>('markPermissionRequested');
      } on MissingPluginException {
        // Tests and platforms without the optional native bridge use the
        // plugin result as a best-effort fallback.
      } on PlatformException {
        // A missing/older host implementation must not block reminders.
      }
      final state = await readPermissionState();
      return state.isGranted ||
          (state.status == ZarNotificationPermissionStatus.unsupported &&
              result);
    }

    return false;
  }

  /// Reads notification authorization from the operating system.
  ///
  /// Android uses a tiny host bridge to distinguish a first request from a
  /// previously denied permission and to separate app-level notification
  /// disablement from POST_NOTIFICATIONS. iOS maps the native authorization
  /// status, including provisional authorization. If a host bridge is not
  /// available (for example in a widget test), the plugin APIs remain a safe
  /// fallback.
  Future<ZarNotificationPermissionState> readPermissionState() async {
    if (kIsWeb) return const ZarNotificationPermissionState.unsupported();
    await initialize();

    if (defaultTargetPlatform == TargetPlatform.android) {
      try {
        final raw = await _permissionChannel.invokeMethod<Object?>(
          'getPermissionState',
        );
        if (raw is Map) {
          final status = raw['status']?.toString();
          return switch (status) {
            'granted' => const ZarNotificationPermissionState.granted(),
            'disabled' => const ZarNotificationPermissionState.disabled(),
            'notDetermined' =>
              const ZarNotificationPermissionState.notDetermined(),
            'denied' => const ZarNotificationPermissionState.denied(),
            _ => const ZarNotificationPermissionState.unsupported(),
          };
        }
      } on MissingPluginException {
        // Fall through to the plugin API for tests/older hosts.
      } on PlatformException {
        // Fall through to the plugin API for a graceful compatibility path.
      }

      final android = _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      if (android == null) {
        return const ZarNotificationPermissionState.unsupported();
      }
      final enabled = await android.areNotificationsEnabled();
      if (enabled == null) {
        return const ZarNotificationPermissionState.unsupported();
      }
      return enabled
          ? const ZarNotificationPermissionState.granted()
          : const ZarNotificationPermissionState.denied();
    }

    if (defaultTargetPlatform == TargetPlatform.iOS) {
      try {
        final raw = await _permissionChannel.invokeMethod<Object?>(
          'getPermissionState',
        );
        if (raw is Map) {
          final status = raw['status']?.toString();
          return switch (status) {
            'granted' => const ZarNotificationPermissionState.granted(),
            'provisional' => const ZarNotificationPermissionState.provisional(),
            'notDetermined' =>
              const ZarNotificationPermissionState.notDetermined(),
            'denied' => const ZarNotificationPermissionState.denied(),
            _ => const ZarNotificationPermissionState.unsupported(),
          };
        }
      } on MissingPluginException {
        // Fall through to the plugin API for tests/older hosts.
      } on PlatformException {
        // Fall through to the plugin API for a graceful compatibility path.
      }

      final ios = _plugin
          .resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin
          >();
      if (ios == null) {
        return const ZarNotificationPermissionState.unsupported();
      }
      final options = await ios.checkPermissions();
      if (options == null) {
        return const ZarNotificationPermissionState.unsupported();
      }
      if (options.isProvisionalEnabled) {
        return const ZarNotificationPermissionState.provisional();
      }
      return options.isEnabled
          ? const ZarNotificationPermissionState.granted()
          : const ZarNotificationPermissionState.denied();
    }

    return const ZarNotificationPermissionState.unsupported();
  }

  Future<bool> openSystemNotificationSettings() async {
    if (kIsWeb) return false;
    await initialize();
    if (defaultTargetPlatform == TargetPlatform.windows) return false;
    return await _plugin.openAppNotificationSettings() ?? false;
  }

  Future<String?> initialRecordId() async {
    if (kIsWeb) return null;
    await initialize();
    final details = await _plugin.getNotificationAppLaunchDetails();
    return _recordIdFromPayload(details?.notificationResponse?.payload);
  }

  @override
  Future<void> replaceForRecord({
    required String recordId,
    required DateTime dueAt,
    required ReminderPlan plan,
    required String title,
    required String body,
  }) => _serial(() async {
    final spec = _NativeReminderSpec(
      recordId: recordId,
      dueAt: dueAt,
      plan: plan,
      title: title,
      body: body,
    );
    _specs[recordId] = spec;
    if (kIsWeb) return;
    await initialize();

    if (_isIos) {
      await _cancelNativeForRecord(recordId, keepMatching: spec);
      await _rebuildIosQueue();
      return;
    }

    await _cancelNativeForRecord(recordId, keepMatching: spec);
    if (_enabled) await _scheduleSpec(spec);
  });

  Future<void> _rebuildIosQueue() async {
    await _plugin.cancelAllPendingNotifications();
    if (!_enabled) return;

    final now = DateTime.now().toUtc();
    final candidates = <NativeReminderCandidate<_NativeScheduledReminder>>[];
    for (final spec in _specs.values) {
      for (final fireAt in spec.plan.resolveTimes(spec.dueAt)) {
        final utc = fireAt.toUtc();
        if (!utc.isAfter(now)) continue;
        final scheduled = _NativeScheduledReminder(spec: spec, fireAt: utc);
        candidates.add(NativeReminderCandidate(value: scheduled, fireAt: utc));
      }
    }

    final selected = capacityPolicy.earliestForIos(candidates, now: now);
    for (final candidate in selected) {
      await _scheduleSingle(candidate.value.spec, candidate.value.fireAt);
    }
  }

  Future<void> _cancelAllNative() async {
    // Also remove already displayed persistent/private-content notifications.
    await _plugin.cancelAll();
  }

  Future<void> _scheduleSpec(_NativeReminderSpec spec) async {
    final now = DateTime.now().toUtc();
    for (final fireAt in spec.plan.resolveTimes(spec.dueAt)) {
      final utc = fireAt.toUtc();
      if (!utc.isAfter(now)) continue;
      await _scheduleSingle(spec, utc);
    }
  }

  Future<void> _scheduleSingle(_NativeReminderSpec spec, DateTime utc) async {
    final channelId = androidChannelId(
      alarm: _persistentAlarm,
      sound: _playSound,
      vibration: _enableVibration,
    );
    await _plugin.zonedSchedule(
      id: _stableNotificationId(spec.recordId, utc),
      title: spec.title,
      body: spec.body,
      scheduledDate: tz.TZDateTime.from(utc, _location),
      notificationDetails: NotificationDetails(
        android: AndroidNotificationDetails(
          channelId,
          _channelName,
          channelDescription: _channelDescription,
          importance: _persistentAlarm ? Importance.max : Importance.high,
          priority: _persistentAlarm ? Priority.max : Priority.high,
          playSound: _playSound,
          enableVibration: _enableVibration,
          autoCancel: !_persistentAlarm,
          ongoing: _persistentAlarm,
          tag: '$_payloadPrefix${spec.recordId}',
          category: _persistentAlarm
              ? AndroidNotificationCategory.alarm
              : AndroidNotificationCategory.reminder,
          audioAttributesUsage: _persistentAlarm
              ? AudioAttributesUsage.alarm
              : AudioAttributesUsage.notification,
          icon: 'ic_stat_zar',
        ),
        iOS: DarwinNotificationDetails(
          presentAlert: true,
          presentBadge: true,
          presentSound: _playSound,
        ),
      ),
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      payload: '$_payloadPrefix${spec.recordId}',
    );
  }

  @override
  Future<void> cancelForRecord(String recordId) => _serial(() async {
    _specs.remove(recordId);
    if (kIsWeb) return;
    await initialize();

    if (_isIos) {
      await _cancelNativeForRecord(recordId);
      await _rebuildIosQueue();
      return;
    }

    await _cancelNativeForRecord(recordId);
  });

  Future<void> _cancelNativeForRecord(
    String recordId, {
    _NativeReminderSpec? keepMatching,
  }) async {
    final payload = '$_payloadPrefix$recordId';
    final pending = await _plugin.pendingNotificationRequests();
    for (final request in pending.where((item) => item.payload == payload)) {
      await _plugin.cancel(id: request.id);
      if (defaultTargetPlatform == TargetPlatform.android) {
        await _plugin.cancel(id: request.id, tag: payload);
      }
    }
    if (defaultTargetPlatform == TargetPlatform.android || _isIos) {
      final active = await _plugin.getActiveNotifications();
      for (final notification in active.where(
        (item) => item.tag == payload || item.payload == payload,
      )) {
        final unchanged =
            keepMatching != null &&
            notification.title == keepMatching.title &&
            notification.body == keepMatching.body &&
            keepMatching.plan
                .resolveTimes(keepMatching.dueAt)
                .any(
                  (time) =>
                      _stableNotificationId(recordId, time) == notification.id,
                );
        if (unchanged) continue;
        if (notification.id != null) {
          await _plugin.cancel(
            id: notification.id!,
            tag: _isIos ? null : payload,
          );
        }
      }
    }
  }

  @override
  Future<List<ScheduledReminder>> pendingForRecord(String recordId) async {
    await _operations;
    if (kIsWeb || !_enabled) return const [];
    await initialize();
    final spec = _specs[recordId];
    if (spec == null) return const [];
    final pendingIds = (await _plugin.pendingNotificationRequests())
        .where((item) => item.payload == '$_payloadPrefix$recordId')
        .map((item) => item.id)
        .toSet();
    return spec.plan
        .resolveTimes(spec.dueAt)
        .where((time) {
          return pendingIds.contains(_stableNotificationId(recordId, time));
        })
        .map(
          (time) => ScheduledReminder(
            id: _stableNotificationId(recordId, time).toString(),
            recordId: recordId,
            scheduledAt: time,
            title: spec.title,
            body: spec.body,
          ),
        )
        .toList(growable: false);
  }

  static String? _recordIdFromPayload(String? payload) {
    if (payload == null || !payload.startsWith(_payloadPrefix)) return null;
    final id = payload.substring(_payloadPrefix.length);
    return id.isEmpty ? null : id;
  }

  static int _stableNotificationId(String recordId, DateTime scheduledAt) {
    var hash = 0x811c9dc5;
    final value = '$recordId:${scheduledAt.toUtc().millisecondsSinceEpoch}';
    for (final unit in value.codeUnits) {
      hash ^= unit;
      hash = (hash * 0x01000193) & 0x7fffffff;
    }
    return hash == 0 ? 1 : hash;
  }
}
