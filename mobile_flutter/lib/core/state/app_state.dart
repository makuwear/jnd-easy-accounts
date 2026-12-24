import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../api/api_client.dart';
import '../local/local_db.dart';
import '../utils/safe_cast.dart';

class AppState extends ChangeNotifier {
  static const defaultApiUrl = 'https://jnd-easy-accounts-api.vercel.app/api/v1';
  final FlutterSecureStorage _secure = const FlutterSecureStorage();
  final ApiClient api = ApiClient(baseUrl: defaultApiUrl);
  final LocalDb local = LocalDb.instance;

  Map<String, dynamic>? user;
  Map<String, dynamic>? activeCompany;
  Map<String, String> companyConfig = {};
  bool initialized = false;
  bool pinVerified = false;

  // 10-second background auto-sync state
  Timer? _syncTimer;
  bool isSyncing = false;
  int pendingSyncCount = 0;
  String syncStatusText = 'Cloud Ready';
  DateTime? lastSyncedAt;
  String? lastLocalBackupPath;
  int _dataRevision = 0;
  int get dataRevision => _dataRevision;

  Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    final savedUrl = prefs.getString('api_base_url');
    if (savedUrl != null && savedUrl.isNotEmpty) {
      if (savedUrl.contains('jnd-easy-accounts-api.onrender.com')) {
        api.baseUrl = defaultApiUrl;
        await prefs.setString('api_base_url', defaultApiUrl);
      } else {
        api.baseUrl = savedUrl;
      }
    }
    final token = await _secure.read(key: 'auth_token');
    final cachedUser = prefs.getString('cached_user');
    if (cachedUser != null && cachedUser.isNotEmpty) {
      try {
        user = Map<String, dynamic>.from(jsonDecode(cachedUser));
      } catch (_) {}
    }

    final cachedCompany = prefs.getString('active_company_json');
    if (cachedCompany != null && cachedCompany.isNotEmpty) {
      try {
        activeCompany = Map<String, dynamic>.from(jsonDecode(cachedCompany));
        api.companyId = toIntOrNull(activeCompany?['id']);
      } catch (_) {}
    }

    if (token != null && token.isNotEmpty) {
      api.token = token;
      await _loadConfigFromLocal();
      startAutoSyncLoop();
      // Non-blocking background user refresh + server pre-warm
      unawaited(_refreshUserInBackground());
    } else {
      // Pre-warm cloud server silently while on LoginScreen
      unawaited(api.get('/health').then((_) {}, onError: (_) {}));
    }
    pendingSyncCount = await local.queuedCount();
    initialized = true;
    notifyListeners();
  }

  void onAppLifecycleChanged(AppLifecycleState state) {
    if (api.token == null || api.companyId == null) return;
    if (state == AppLifecycleState.resumed || state == AppLifecycleState.paused) {
      unawaited(syncNow(forceSnapshot: false));
    }
  }

  Future<void> _refreshUserInBackground() async {
    try {
      final res = await api.get('/auth/me');
      if (res['user'] is Map) {
        user = Map<String, dynamic>.from(res['user']);
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('cached_user', jsonEncode(user));
        notifyListeners();
      }
    } catch (e) {
      if (e is ApiException && e.statusCode == 401) {
        await logout();
      }
    }
  }

  void startAutoSyncLoop() {
    _syncTimer?.cancel();
    _syncTimer = Timer.periodic(const Duration(seconds: 10), (_) {
      unawaited(syncNow());
    });
  }

  void stopAutoSyncLoop() {
    _syncTimer?.cancel();
    _syncTimer = null;
  }

  @override
  void dispose() {
    stopAutoSyncLoop();
    super.dispose();
  }

  Future<void> setApiUrl(String url) async {
    final clean = url.trim();
    api.baseUrl = clean;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('api_base_url', clean);
    notifyListeners();
  }

  Future<void> login(String email, String password) async {
    final res = await api.post('/auth/login', {
      'email': email.trim(),
      'password': password,
      'device_name': 'android-app',
    });
    api.token = res['token'].toString();
    user = Map<String, dynamic>.from(res['user']);
    await _secure.write(key: 'auth_token', value: api.token);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('cached_user', jsonEncode(user));
    pinVerified = true;
    startAutoSyncLoop();
    notifyListeners();
  }

  Future<void> register(String name, String email, String phone, String password) async {
    final res = await api.post('/auth/register', {
      'name': name.trim(),
      'email': email.trim(),
      'phone': phone.trim(),
      'password': password,
      'password_confirmation': password,
    });
    api.token = res['token'].toString();
    user = Map<String, dynamic>.from(res['user']);
    await _secure.write(key: 'auth_token', value: api.token);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('cached_user', jsonEncode(user));
    pinVerified = true;
    startAutoSyncLoop();
    notifyListeners();
  }

  Future<void> logout() async {
    stopAutoSyncLoop();
    try {
      if (api.token != null) await api.post('/auth/logout');
    } catch (_) {}
    api.token = null;
    api.companyId = null;
    user = null;
    activeCompany = null;
    companyConfig = {};
    pinVerified = false;
    await _secure.delete(key: 'auth_token');
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('cached_user');
    await prefs.remove('active_company_json');
    notifyListeners();
  }

  Future<void> selectCompany(Map<String, dynamic> company) async {
    activeCompany = company;
    api.companyId = toIntOrNull(company['id']);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('active_company_json', jsonEncode(company));
    if (api.companyId != null) {
      await local.ensureDefaultCompanyBootstrap(api.companyId!);
    }
    await _loadConfigFromLocal();
    lastLocalBackupPath = await local.getMeta('last_backup_path_${api.companyId}');
    pendingSyncCount = await local.queuedCount(api.companyId);
    _dataRevision++;
    notifyListeners();
    unawaited(syncNow(forceSnapshot: false));
  }

  Future<void> _loadConfigFromLocal() async {
    if (api.companyId == null) return;
    final list = await local.getEntities(api.companyId!, 'configuration');
    final map = <String, String>{};
    for (final item in list) {
      final k = (item['name'] ?? '').toString();
      if (k.isNotEmpty) {
        map[k] = (item['value'] ?? '').toString();
      }
    }
    companyConfig = map;
  }

  Future<void> refreshCompanyConfig() async {
    await _loadConfigFromLocal();
    notifyListeners();
  }

  Future<void> updateActiveCompanyLocal(Map<String, dynamic> updated) async {
    activeCompany = updated;
    final cid = toIntOrNull(updated['id']);
    if (cid != null) {
      final list = await local.getCompanies();
      final idx = list.indexWhere((c) => toIntOrNull(c['id']) == cid);
      if (idx >= 0) {
        list[idx] = updated;
      } else {
        list.add(updated);
      }
      await local.saveCompanies(list);
    }
    _dataRevision++;
    notifyListeners();
  }

  Future<void> queueVoucherAttachment(int voucherId, File file) async {
    final companyId = api.companyId;
    if (companyId == null) return;
    if (voucherId > 0) {
      try {
        await api.uploadFile('/vouchers/$voucherId/attachments', 'file', file);
        unawaited(syncNow());
        return;
      } catch (_) {}
    }
    final key = 'pending_attachments_$companyId';
    final raw = await local.getMeta(key);
    final list = raw != null && raw.isNotEmpty ? List<dynamic>.from(jsonDecode(raw)) : <dynamic>[];
    list.add({'voucher_id': voucherId, 'file_path': file.path});
    await local.setMeta(key, jsonEncode(list));
  }

  Future<void> _flushPendingAttachments(int companyId, Map<dynamic, dynamic> voucherIdMap) async {
    final key = 'pending_attachments_$companyId';
    final raw = await local.getMeta(key);
    if (raw == null || raw.isEmpty) return;
    final list = List<dynamic>.from(jsonDecode(raw));
    if (list.isEmpty) return;

    final remaining = <dynamic>[];
    for (final item in list) {
      if (item is! Map) continue;
      var vid = toIntOrNull(item['voucher_id']);
      if (vid != null && voucherIdMap.containsKey(vid.toString())) {
        vid = toIntOrNull(voucherIdMap[vid.toString()]) ?? vid;
      } else if (vid != null && voucherIdMap.containsKey(vid)) {
        vid = toIntOrNull(voucherIdMap[vid]) ?? vid;
      }
      final path = (item['file_path'] ?? '').toString();
      final f = File(path);
      if (!await f.exists()) continue;

      if (vid != null && vid > 0) {
        try {
          await api.uploadFile('/vouchers/$vid/attachments', 'file', f);
        } catch (_) {
          remaining.add({'voucher_id': vid, 'file_path': path});
        }
      } else {
        remaining.add({'voucher_id': vid, 'file_path': path});
      }
    }
    await local.setMeta(key, jsonEncode(remaining));
  }

  Future<void> _writeLocalBackupQuietly(int companyId) async {
    if (activeCompany == null) return;
    try {
      lastLocalBackupPath = await local.writeLocalBackupSnapshot(companyId, activeCompany!);
    } catch (_) {}
  }

  Future<void> syncNow({bool forceSnapshot = false}) async {
    if (isSyncing || api.token == null || api.companyId == null) return;
    final companyId = api.companyId!;
    final prevStatus = syncStatusText;
    final prevPending = pendingSyncCount;
    isSyncing = true;
    var didChangeData = false;
    if (forceSnapshot || prevPending > 0) {
      syncStatusText = 'Syncing...';
      notifyListeners();
    }

    try {
      var didMutateServer = false;
      final voucherIdMap = <dynamic, dynamic>{};

      // 1. Push any queued local edits first
      final queued = await local.getQueuedOps(companyId);
      if (queued.isNotEmpty) {
        didMutateServer = true;
        final ops = queued.map((q) => {
          'entity': q['entity'],
          'action': q['action'],
          'local_id': q['local_id'],
          'remote_id': q['remote_id'],
          'payload': jsonDecode(q['payload_json'].toString()),
        }).toList();

        final pushRes = await api.post('/sync/push', {
          'operations': ops,
          'create_snapshot': true,
        });
        await local.removeQueuedIds(queued.map((q) => q['queue_id'] as int).toList());
        final idMap = Map<String, dynamic>.from(pushRes['id_map'] ?? {});
        for (final entry in idMap.entries) {
          final entity = entry.key;
          if (entry.value is Map) {
            if (entity == 'voucher') {
              voucherIdMap.addAll(entry.value as Map);
            }
            for (final idPair in (entry.value as Map).entries) {
              final oldId = int.tryParse(idPair.key.toString());
              final newId = int.tryParse(idPair.value.toString());
              if (oldId != null && newId != null && oldId != newId) {
                await local.replaceIdReferences(companyId, entity, oldId, newId);
              }
            }
          }
        }
      } else if (forceSnapshot) {
        didMutateServer = true;
        await api.post('/company/backup-drive');
      }

      if (api.companyId != companyId) return;
      await _flushPendingAttachments(companyId, voucherIdMap);

      // Avoid clobbering brand-new edits queued while /sync/push was in flight
      final queuedAfterPush = await local.queuedCount(companyId);
      if (queuedAfterPush > 0) {
        pendingSyncCount = queuedAfterPush;
        syncStatusText = 'Syncing ($queuedAfterPush pending)...';
        didChangeData = true;
        return;
      }

      // 2. Pull fresh cloud state (lightweight delta check unless first sync or forced)
      final existingLedgers = await local.getEntities(companyId, 'ledger');
      final lastServerTime = await local.getMeta('last_server_time_$companyId');
      final hasRealServerData = existingLedgers.any((l) => (toIntOrNull(l['id']) ?? -1) > 0);
      final query = (!forceSnapshot && !didMutateServer && hasRealServerData && lastServerTime != null)
          ? {'since': lastServerTime}
          : null;

      final boot = await api.get('/sync/bootstrap', query: query);
      if (api.companyId != companyId) return;

      if (boot['unchanged'] != true) {
        if (boot['company'] is Map) {
          activeCompany = Map<String, dynamic>.from(boot['company']);
        }
        await local.restoreSnapshotToLocal(companyId, boot);
        await _loadConfigFromLocal();
        unawaited(_writeLocalBackupQuietly(companyId));
        _dataRevision++;
        didChangeData = true;
      }

      if (boot['server_time'] != null) {
        await local.setMeta('last_server_time_$companyId', boot['server_time'].toString());
      }

      lastSyncedAt = DateTime.now();
      pendingSyncCount = await local.queuedCount(companyId);
      syncStatusText = 'Synced • 10s Auto';
    } on ApiException catch (e) {
      if (e.statusCode == 401) {
        await logout();
        return;
      }
      pendingSyncCount = await local.queuedCount(companyId);
      syncStatusText = pendingSyncCount > 0 ? 'Offline • $pendingSyncCount queued' : 'Offline • Local Mode';
    } catch (_) {
      pendingSyncCount = await local.queuedCount(companyId);
      syncStatusText = pendingSyncCount > 0 ? 'Offline • $pendingSyncCount queued' : 'Offline • Local Mode';
    } finally {
      isSyncing = false;
      if (didChangeData || syncStatusText != prevStatus || pendingSyncCount != prevPending) {
        notifyListeners();
      }
    }
  }

  /// Instant local write + local balance/stock math + async local backup + queue for 10s cloud sync
  Future<int> saveEntityLocalFirst({
    required String entity,
    int? existingId,
    required Map<String, dynamic> record,
    required Map<String, dynamic> pushPayload,
  }) async {
    final companyId = api.companyId!;
    final id = existingId ?? await local.nextTempId();
    record['id'] = id;
    await local.upsertEntity(companyId, entity, id, record);
    await local.enqueueOp(
      companyId: companyId,
      entity: entity,
      action: 'upsert',
      localId: id,
      remoteId: existingId != null && existingId > 0 ? existingId : null,
      payload: pushPayload,
    );
    if (entity == 'voucher' || entity == 'ledger' || entity == 'item') {
      await local.recalculateLocalBalancesAndStock(companyId);
    }
    pendingSyncCount = await local.queuedCount(companyId);
    _dataRevision++;
    notifyListeners();
    unawaited(_writeLocalBackupQuietly(companyId));
    unawaited(syncNow());
    return id;
  }

  Future<void> deleteEntityLocalFirst({
    required String entity,
    required int id,
  }) async {
    final companyId = api.companyId!;
    await local.deleteEntity(companyId, entity, id);
    await local.enqueueOp(
      companyId: companyId,
      entity: entity,
      action: 'delete',
      localId: id,
      remoteId: id > 0 ? id : null,
      payload: {},
    );
    if (entity == 'voucher' || entity == 'ledger' || entity == 'item') {
      await local.recalculateLocalBalancesAndStock(companyId);
    }
    pendingSyncCount = await local.queuedCount(companyId);
    _dataRevision++;
    notifyListeners();
    unawaited(_writeLocalBackupQuietly(companyId));
    unawaited(syncNow());
  }

  Future<void> saveConfigurationsLocalFirst(Map<String, String> settings) async {
    final companyId = api.companyId!;
    companyConfig.addAll(settings);
    await local.upsertConfigurations(companyId, settings);
    await local.enqueueOp(
      companyId: companyId,
      entity: 'configuration',
      action: 'upsert',
      payload: {'settings': settings},
    );
    if (activeCompany != null) {
      lastLocalBackupPath = await local.writeLocalBackupSnapshot(companyId, activeCompany!);
    }
    pendingSyncCount = await local.queuedCount(companyId);
    _dataRevision++;
    notifyListeners();
    unawaited(syncNow());
  }

  Future<void> restoreFromCloud({int? backupId}) async {
    if (api.companyId == null) return;
    final companyId = api.companyId!;
    while (isSyncing) {
      await Future.delayed(const Duration(milliseconds: 100));
    }
    isSyncing = true;
    notifyListeners();
    try {
      final res = await api.post('/sync/restore', backupId != null ? {'backup_id': backupId} : {});
      if (res['company'] is Map) {
        activeCompany = Map<String, dynamic>.from(res['company']);
      }
      await local.clearQueuedForCompany(companyId);
      await local.restoreSnapshotToLocal(companyId, res);
      await _loadConfigFromLocal();
      if (res['server_time'] != null) {
        await local.setMeta('last_server_time_$companyId', res['server_time'].toString());
      }
      if (activeCompany != null) {
        lastLocalBackupPath = await local.writeLocalBackupSnapshot(companyId, activeCompany!);
      }
      lastSyncedAt = DateTime.now();
      pendingSyncCount = 0;
      syncStatusText = 'Restored & Synced';
      _dataRevision++;
    } finally {
      isSyncing = false;
      notifyListeners();
    }
  }

  Future<bool> restoreFromLocalFile(File file) async {
    if (api.companyId == null) return false;
    final companyId = api.companyId!;
    final raw = await file.readAsString();
    final snap = Map<String, dynamic>.from(jsonDecode(raw));

    while (isSyncing) {
      await Future.delayed(const Duration(milliseconds: 100));
    }
    isSyncing = true;
    notifyListeners();
    var syncedToCloud = false;
    try {
      try {
        final res = await api.post('/sync/restore', {'snapshot': snap});
        if (res['company'] is Map) {
          activeCompany = Map<String, dynamic>.from(res['company']);
        }
        await local.clearQueuedForCompany(companyId);
        await local.restoreSnapshotToLocal(companyId, res);
        if (res['server_time'] != null) {
          await local.setMeta('last_server_time_$companyId', res['server_time'].toString());
        }
        syncedToCloud = true;
        syncStatusText = 'Restored & Synced';
      } catch (_) {
        // Offline fallback: restore locally right away so data is accessible
        await local.restoreSnapshotToLocal(companyId, snap);
        syncStatusText = 'Restored Locally (Offline)';
      }
      await _loadConfigFromLocal();
      if (activeCompany != null) {
        lastLocalBackupPath = await local.writeLocalBackupSnapshot(companyId, activeCompany!);
      }
      pendingSyncCount = await local.queuedCount(companyId);
      _dataRevision++;
    } finally {
      isSyncing = false;
      notifyListeners();
    }
    return syncedToCloud;
  }

  Future<List<Map<String, dynamic>>> getCurrenciesCached({String search = ''}) async {
    List<Map<String, dynamic>> all = [];
    final cachedRaw = await local.getMeta('currencies_cache');
    if (cachedRaw != null && cachedRaw.isNotEmpty) {
      try {
        all = (jsonDecode(cachedRaw) as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
      } catch (_) {}
    }
    if (all.isEmpty) {
      final res = await api.get('/currencies');
      all = (res['currencies'] as List? ?? []).map((e) => Map<String, dynamic>.from(e as Map)).toList();
      await local.setMeta('currencies_cache', jsonEncode(all));
    }
    final q = search.trim().toLowerCase();
    if (q.isEmpty) return all;
    return all.where((c) {
      return (c['code'] ?? '').toString().toLowerCase().contains(q) ||
          (c['name'] ?? '').toString().toLowerCase().contains(q) ||
          (c['country'] ?? '').toString().toLowerCase().contains(q);
    }).toList();
  }

  bool isFeatureEnabled(String key, {bool fallback = false}) {
    final val = companyConfig[key];
    if (val == null) return fallback;
    return val.toLowerCase() == 'yes' || val == 'true' || val == '1';
  }

  String get currencySymbol => (activeCompany?['currency_symbol'] ?? companyConfig['SC1'] ?? '₹').toString();

  int get decimalPrecision => toInt(activeCompany?['decimal_precision'] ?? companyConfig['D1'], 2);

  int get currencyDecimals => decimalPrecision;

  String get currency2Symbol => (activeCompany?['currency2_symbol'] ?? companyConfig['SC2'] ?? 'Fn').toString();

  int get currency2Decimals => toInt(companyConfig['D2'], 3);

  String get dateFormatPattern {
    final raw = companyConfig['DateFormat'] ?? activeCompany?['date_format'] ?? 'yyyy-MM-dd';
    return raw.isEmpty ? 'yyyy-MM-dd' : raw;
  }

  String formatDate(dynamic dateInput) {
    if (dateInput == null) return '';
    try {
      final dt = dateInput is DateTime ? dateInput : DateTime.parse(dateInput.toString());
      return DateFormat(dateFormatPattern).format(dt.toLocal());
    } catch (_) {
      return dateInput.toString().split('T').first;
    }
  }

  String formatAmount(dynamic value, {bool withDrCr = false}) {
    final numVal = toDouble(value);
    final absVal = numVal.abs().toStringAsFixed(decimalPrecision);
    if (!withDrCr) return '$currencySymbol $absVal';
    final dr = companyConfig['Short_Debit'] ?? '+';
    final cr = companyConfig['Short_Credit'] ?? '-';
    final pos = companyConfig['Short_DrCr_Position'] ?? 'Prefix';
    final tag = numVal < 0 ? cr : dr;
    if (pos == 'Suffix') return '$currencySymbol $absVal $tag';
    return '$tag $currencySymbol $absVal';
  }
}
