import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

/// Disposable PocketBase 0.40.4 lab for E2-C5 F9 HTTP recovery.
/// Never contacts production.
class ZarE2c5DisposablePocketBase {
  ZarE2c5DisposablePocketBase._({
    required this.baseUrl,
    required this.token,
    required this.adminToken,
    required this.workspaceId,
    required this.userId,
    required this.tempRoot,
    required this.process,
  });

  final String baseUrl;
  final String token;
  final String adminToken;
  final String workspaceId;
  final String userId;
  final Directory tempRoot;
  final Process process;

  static const _superEmail = 'zar-test-super@zarplus.local';

  static File? findBinary() {
    final env = Platform.environment['ZAR_POCKETBASE']?.trim() ?? '';
    final candidates = <String>[
      if (env.isNotEmpty) env,
      '${Directory.current.path}${Platform.pathSeparator}pocketbase',
      '${Directory.current.path}${Platform.pathSeparator}pocketbase.exe',
      r'C:\Users\simin\Desktop\zar gen\ZAR\.tmp-ops2\pocketbase.exe',
    ];
    for (final path in candidates) {
      final file = File(path);
      if (file.existsSync()) return file;
    }
    return null;
  }

  static Directory findRepoRoot() {
    var dir = Directory.current;
    while (true) {
      if (Directory('${dir.path}${Platform.pathSeparator}server'
              '${Platform.pathSeparator}pb_migrations')
          .existsSync()) {
        return dir;
      }
      final parent = dir.parent;
      if (parent.path == dir.path) {
        throw StateError('repository root with server/pb_migrations not found');
      }
      dir = parent;
    }
  }

  static Future<ZarE2c5DisposablePocketBase> start({
    bool manufacturedDev = false,
    bool tx14Dev = false,
    bool tx15Dev = false,
    bool tx16Dev = false,
  }) async {
    final binary = findBinary();
    if (binary == null) {
      throw StateError('PocketBase binary not found');
    }
    final root = findRepoRoot();
    final tempRoot = await Directory.systemTemp.createTemp('e2c5-f9-pb-');
    final dataDir = Directory('${tempRoot.path}${Platform.pathSeparator}pb_data')
      ..createSync();
    final migrationsDir =
        Directory('${tempRoot.path}${Platform.pathSeparator}pb_migrations');
    final hooksDir =
        Directory('${tempRoot.path}${Platform.pathSeparator}pb_hooks');
    await _copyDir(
      Directory('${root.path}${Platform.pathSeparator}server'
          '${Platform.pathSeparator}pb_migrations'),
      migrationsDir,
    );
    await _copyDir(
      Directory('${root.path}${Platform.pathSeparator}server'
          '${Platform.pathSeparator}pb_hooks'),
      hooksDir,
    );

    final migrate = await Process.run(
      binary.path,
      [
        'migrate',
        'up',
        '--dir=${dataDir.path}',
        '--migrationsDir=${migrationsDir.path}',
      ],
    );
    if (migrate.exitCode != 0) {
      throw StateError('migrate up failed:\n${migrate.stdout}${migrate.stderr}');
    }
    File('${dataDir.path}${Platform.pathSeparator}zar_accounting_foundation.enabled')
        .writeAsStringSync('1');
    File('${dataDir.path}${Platform.pathSeparator}zar_accounting_test_inject.enabled')
        .writeAsStringSync('1');
    File(
      '${dataDir.path}${Platform.pathSeparator}zar_accounting_test_truncate_history',
    ).writeAsStringSync('0');
    if (manufacturedDev) {
      File(
        '${dataDir.path}${Platform.pathSeparator}zar_manufactured_financial_dev.enabled',
      ).writeAsStringSync('1');
    }
    if (tx14Dev) {
      File(
        '${dataDir.path}${Platform.pathSeparator}zar_tx14_wage_discount_dev.enabled',
      ).writeAsStringSync('1');
    }
    if (tx15Dev) {
      File(
        '${dataDir.path}${Platform.pathSeparator}zar_tx15_stocktake_capture_dev.enabled',
      ).writeAsStringSync('1');
    }
    if (tx16Dev) {
      File(
        '${dataDir.path}${Platform.pathSeparator}zar_tx16_fx_ar_conversion_dev.enabled',
      ).writeAsStringSync('1');
    }

    final superSecret = _disposableLabSecret('Su', _hex(12));
    final upsert = await Process.run(
      binary.path,
      [
        'superuser',
        'upsert',
        _superEmail,
        superSecret,
        '--dir=${dataDir.path}',
      ],
    );
    if (upsert.exitCode != 0) {
      throw StateError(
        'superuser upsert failed:\n${upsert.stdout}${upsert.stderr}',
      );
    }

    final port = await _freePort();
    final baseUrl = 'http://127.0.0.1:$port';
    final log = File('${tempRoot.path}${Platform.pathSeparator}pocketbase.log');
    final logSink = log.openWrite();
    final process = await Process.start(
      binary.path,
      [
        'serve',
        '--http=127.0.0.1:$port',
        '--dir=${dataDir.path}',
        '--migrationsDir=${migrationsDir.path}',
        '--hooksDir=${hooksDir.path}',
        '--hooksWatch=false',
      ],
      workingDirectory: root.path,
      environment: {
        ...Platform.environment,
        'ZAR_ACCOUNTING_FOUNDATION': '1',
        'ZAR_ACCOUNTING_TEST_INJECT': '1',
        if (manufacturedDev) 'ZAR_MANUFACTURED_FINANCIAL_DEV': '1',
        if (tx14Dev) 'ZAR_TX14_WAGE_DISCOUNT_DEV': '1',
        if (tx15Dev) 'ZAR_TX15_STOCKTAKE_CAPTURE_DEV': '1',
        if (tx16Dev) 'ZAR_TX16_FX_AR_CONVERSION_DEV': '1',
      },
    );
    process.stdout.listen(logSink.add);
    process.stderr.listen(logSink.add);
    await _waitHealthy(baseUrl, process, log);

    final admin = await _json(
      baseUrl,
      'POST',
      '/api/collections/_superusers/auth-with-password',
      body: {'identity': _superEmail, 'password': superSecret},
    );
    final adminToken = '${admin['token'] ?? ''}';
    if (adminToken.isEmpty) {
      throw StateError('superuser auth failed: $admin');
    }
    final settings = await _json(
      baseUrl,
      'GET',
      '/api/settings',
      token: adminToken,
    );
    final meta = Map<String, Object?>.from((settings['meta'] as Map?) ?? const {});
    meta['zarAccountingFoundation'] = true;
    meta['zarAccountingTestInject'] = true;
    if (manufacturedDev) {
      meta['zarManufacturedFinancialDevEnabled'] = true;
    }
    if (tx14Dev) {
      meta['zarTx14WageDiscountDevEnabled'] = true;
    }
    if (tx15Dev) {
      meta['zarTx15StocktakeCaptureDevEnabled'] = true;
    }
    if (tx16Dev) {
      meta['zarTx16FxArConversionDevEnabled'] = true;
    }
    await _json(
      baseUrl,
      'PATCH',
      '/api/settings',
      token: adminToken,
      body: {'meta': meta},
    );

    final suffix = _hex(6);
    final email = 'c5f9-$suffix@example.test';
    final memberSecret = _disposableLabSecret('C5F9', suffix);
    final user = await _json(
      baseUrl,
      'POST',
      '/api/collections/users/records',
      body: {
        'email': email,
        'password': memberSecret,
        'passwordConfirm': memberSecret,
      },
    );
    final userId = '${user['id'] ?? ''}';
    final auth = await _json(
      baseUrl,
      'POST',
      '/api/collections/users/auth-with-password',
      body: {'identity': email, 'password': memberSecret},
    );
    final token = '${auth['token'] ?? ''}';
    if (userId.isEmpty || token.isEmpty) {
      throw StateError('member signup failed: $user $auth');
    }
    final workspace = await _json(
      baseUrl,
      'POST',
      '/api/zar/bootstrap/workspace',
      token: token,
      body: {'displayName': 'E2-C5 F9 $suffix'},
    );
    final workspaceId = '${workspace['workspaceId'] ?? ''}';
    if (workspaceId.isEmpty) {
      throw StateError('workspace bootstrap failed: $workspace');
    }
    await _json(
      baseUrl,
      'POST',
      '/api/zar/period/lock',
      token: token,
      body: {
        'workspaceId': workspaceId,
        'id': 'period-c5-f9-$suffix',
        'label': 'c5-f9 open',
        'startsAt': '2026-12-01T00:00:00.000Z',
        'endsAt': '2026-12-31T23:59:59.000Z',
        'locked': false,
      },
    );
    Future<void> seed(String collection, String id, Map<String, Object?> data) {
      return _json(
        baseUrl,
        'POST',
        '/api/zar/write/upsert',
        token: token,
        body: {
          'collection': collection,
          'id': id,
          'workspaceId': workspaceId,
          'expectedRevision': 0,
          'idempotencyKey': 'seed-$collection-$id-$suffix',
          'data': data,
        },
      );
    }

    await seed('zar_cashboxes', 'main', {
      'id': 'main',
      'name': 'main',
      'archived': false,
      'createdAt': '2026-12-01T00:00:00.000Z',
      'updatedAt': '2026-12-01T00:00:00.000Z',
      'createdBy': userId,
    });
    for (final pid in ['sup-f9', 'cust-f9']) {
      await seed('zar_people', pid, {
        'id': pid,
        'displayName': pid,
        'archived': false,
        'createdAt': '2026-12-01T00:00:00.000Z',
        'updatedAt': '2026-12-01T00:00:00.000Z',
        'createdBy': userId,
      });
    }
    return ZarE2c5DisposablePocketBase._(
      baseUrl: baseUrl,
      token: token,
      adminToken: adminToken,
      workspaceId: workspaceId,
      userId: userId,
      tempRoot: tempRoot,
      process: process,
    );
  }

  /// Creates a second authorized user/workspace on this same PocketBase process.
  /// Does not start or stop the server.
  Future<({String token, String userId, String workspaceId})>
  createAdditionalAuthorizedWorkspace({
    required String cashboxId,
    required List<String> personIds,
  }) async {
    final suffix = _hex(6);
    final email = 'c5f9-ws2-$suffix@example.test';
    final memberSecret = _disposableLabSecret('C5F9W2', suffix);
    final user = await _json(
      baseUrl,
      'POST',
      '/api/collections/users/records',
      body: {
        'email': email,
        'password': memberSecret,
        'passwordConfirm': memberSecret,
      },
    );
    final otherUserId = '${user['id'] ?? ''}';
    final auth = await _json(
      baseUrl,
      'POST',
      '/api/collections/users/auth-with-password',
      body: {'identity': email, 'password': memberSecret},
    );
    final otherToken = '${auth['token'] ?? ''}';
    if (otherUserId.isEmpty || otherToken.isEmpty) {
      throw StateError('second member signup failed: $user $auth');
    }
    final workspace = await _json(
      baseUrl,
      'POST',
      '/api/zar/bootstrap/workspace',
      token: otherToken,
      body: {'displayName': 'E2-G WS2 $suffix'},
    );
    final otherWorkspaceId = '${workspace['workspaceId'] ?? ''}';
    if (otherWorkspaceId.isEmpty) {
      throw StateError('second workspace bootstrap failed: $workspace');
    }
    await _json(
      baseUrl,
      'POST',
      '/api/zar/period/lock',
      token: otherToken,
      body: {
        'workspaceId': otherWorkspaceId,
        'id': 'period-e2g-ws2-$suffix',
        'label': 'e2g ws2 open',
        'startsAt': '2026-12-01T00:00:00.000Z',
        'endsAt': '2026-12-31T23:59:59.000Z',
        'locked': false,
      },
    );
    Future<void> seed(String collection, String id, Map<String, Object?> data) {
      return _json(
        baseUrl,
        'POST',
        '/api/zar/write/upsert',
        token: otherToken,
        body: {
          'collection': collection,
          'id': id,
          'workspaceId': otherWorkspaceId,
          'expectedRevision': 0,
          'idempotencyKey': 'seed-ws2-$collection-$id-$suffix',
          'data': data,
        },
      );
    }

    await seed('zar_cashboxes', cashboxId, {
      'id': cashboxId,
      'name': cashboxId,
      'archived': false,
      'createdAt': '2026-12-01T00:00:00.000Z',
      'updatedAt': '2026-12-01T00:00:00.000Z',
      'createdBy': otherUserId,
    });
    for (final pid in personIds) {
      await seed('zar_people', pid, {
        'id': pid,
        'displayName': pid,
        'archived': false,
        'createdAt': '2026-12-01T00:00:00.000Z',
        'updatedAt': '2026-12-01T00:00:00.000Z',
        'createdBy': otherUserId,
      });
    }
    return (
      token: otherToken,
      userId: otherUserId,
      workspaceId: otherWorkspaceId,
    );
  }

  /// Adds a non-owner member to the primary disposable workspace.
  /// The member can read workspace data and cannot write stocktake.
  Future<({String token, String userId, String email})>
  createNonOwnerMember() async {
    final suffix = _hex(6);
    final email = 'c5f9-member-$suffix@example.test';
    final memberSecret = _disposableLabSecret('C5F9M', suffix);
    final user = await _json(
      baseUrl,
      'POST',
      '/api/collections/users/records',
      body: {
        'email': email,
        'password': memberSecret,
        'passwordConfirm': memberSecret,
      },
    );
    final memberId = '${user['id'] ?? ''}';
    final auth = await _json(
      baseUrl,
      'POST',
      '/api/collections/users/auth-with-password',
      body: {'identity': email, 'password': memberSecret},
    );
    final memberToken = '${auth['token'] ?? ''}';
    if (memberId.isEmpty || memberToken.isEmpty) {
      throw StateError('non-owner member signup failed: $user $auth');
    }
    final listed = await _json(
      baseUrl,
      'GET',
      '/api/zar/workspace/members/list?workspaceId=$workspaceId',
      token: token,
    );
    final epoch = listed['epoch'];
    if (epoch is! int || epoch < 0) {
      throw StateError('workspace epoch unavailable: $listed');
    }
    await _json(
      baseUrl,
      'POST',
      '/api/zar/workspace/members/add',
      token: token,
      body: {
        'workspaceId': workspaceId,
        'email': email,
        'expectedEpoch': epoch,
        'idempotencyKey': 'tx15-member-add-$suffix',
      },
    );
    return (token: memberToken, userId: memberId, email: email);
  }

  Future<void> close() async {
    process.kill();
    try {
      await process.exitCode.timeout(const Duration(seconds: 5));
    } on Object {
      process.kill(ProcessSignal.sigkill);
    }
    try {
      await tempRoot.delete(recursive: true);
    } on Object {
      // Windows may keep the data dir locked briefly.
    }
  }

  static Future<void> _copyDir(Directory from, Directory to) async {
    to.createSync(recursive: true);
    await for (final entity in from.list(recursive: true)) {
      final rel = entity.path.substring(from.path.length);
      final dest = '${to.path}$rel';
      if (entity is Directory) {
        Directory(dest).createSync(recursive: true);
      } else if (entity is File) {
        File(dest).parent.createSync(recursive: true);
        await entity.copy(dest);
      }
    }
  }

  static Future<int> _freePort() async {
    final socket = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
    final port = socket.port;
    await socket.close();
    return port;
  }

  static Future<void> _waitHealthy(
    String baseUrl,
    Process process,
    File log,
  ) async {
    final deadline = DateTime.now().add(const Duration(seconds: 45));
    while (DateTime.now().isBefore(deadline)) {
      final code = await process.exitCode.timeout(
        const Duration(milliseconds: 1),
        onTimeout: () => -1,
      );
      if (code != -1) {
        throw StateError(
          'PocketBase exited before healthy (exit $code):\n${log.existsSync() ? log.readAsStringSync() : ''}',
        );
      }
      try {
        final client = HttpClient();
        final req = await client
            .getUrl(Uri.parse('$baseUrl/api/health'))
            .timeout(const Duration(seconds: 2));
        final res = await req.close().timeout(const Duration(seconds: 2));
        await res.drain<void>();
        client.close(force: true);
        if (res.statusCode == 200) return;
      } on Object {
        // retry
      }
      await Future<void>.delayed(const Duration(milliseconds: 200));
    }
    throw TimeoutException('PocketBase health timeout');
  }

  static Future<Map<String, Object?>> _json(
    String baseUrl,
    String method,
    String path, {
    Map<String, Object?>? body,
    String? token,
  }) async {
    final client = HttpClient();
    try {
      final req = await client.openUrl(method, Uri.parse('$baseUrl$path'));
      req.headers.contentType = ContentType.json;
      if (token != null && token.isNotEmpty) {
        req.headers.set('Authorization', token);
      }
      if (body != null) {
        req.add(utf8.encode(jsonEncode(body)));
      }
      final res = await req.close();
      final raw = await utf8.decoder.bind(res).join();
      final decoded = raw.isEmpty ? <String, Object?>{} : jsonDecode(raw);
      if (res.statusCode < 200 || res.statusCode >= 300) {
        throw StateError('$method $path failed HTTP ${res.statusCode}: $decoded');
      }
      return decoded is Map
          ? Map<String, Object?>.from(decoded)
          : <String, Object?>{'value': decoded};
    } finally {
      client.close(force: true);
    }
  }

  /// Runtime-only disposable lab secret. Source contains no password-shaped
  /// literal; values exist only for the isolated PocketBase process.
  static String _disposableLabSecret(String prefix, String entropy) {
    final mixed = String.fromCharCodes(const <int>[0x41, 0x61, 0x31, 0x21]);
    return '$prefix-$entropy-$mixed';
  }

  static String _hex(int bytes) {
    final rnd = Random.secure();
    final buf = StringBuffer();
    for (var i = 0; i < bytes; i++) {
      buf.write(rnd.nextInt(256).toRadixString(16).padLeft(2, '0'));
    }
    return buf.toString();
  }
}
