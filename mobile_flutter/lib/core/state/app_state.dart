import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../api/api_client.dart';
import '../local/local_db.dart';

class AppState extends ChangeNotifier {
  static const defaultApiUrl = 'https://jnd-easy-accounts-api.onrender.com/api/v1';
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
      api.baseUrl = savedUrl;
    }
    final token = await _secure.read(key: 'auth_token');
    final cachedUser = prefs.getString('cached_user');
    if (cachedUser != null && cachedUser.isNotEmpty) {
      try {
        user = Map<String, dynamic>.from(jsonDecode(cachedUser));
      } catch (_) {}
    }

    if (token != null && token.isNotEmpty) {
      api.token = token;
      startAutoSyncLoop();
      // Non-blocking background user refresh (instant app startup)
      unawaited(_refreshUserInBackground());
    }
    pendingSyncCount = await local.queuedCount();
    initialized = true;
    notifyListeners();
  }

  Future<void> _refreshUserInBackground() async {
    try {
      final res = await api.get('/auth/me');
      user = Map<String, dynamic>.from(res['user']);
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('cached_user', jsonEncode(user));
      notifyListeners();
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
    notifyListeners();
  }

  Future<void> selectCompany(Map<String, dynamic> company) async {
    activeCompany = company;
    api.companyId = int.tryParse(company['id'].toString());
    await _loadConfigFromLocal();
    lastLocalBackupPath = await local.getMeta('last_backup_path_${api.companyId}');
    pendingSyncCount = await local.queuedCount(api.companyId);
    notifyListeners();
    // Background sync immediately on company open without blocking UI
    unawaited(syncNow(forceSnapshot: false));
  }

  Future<void> _loadConfigFromLocal() async {
    if (api.companyId == null) return;
    final list = await local.getEntities(api.companyId!, 'configuration');
    final map = <String, String>{};
    for (final item in list) {
      map[item['name'].toString()] = (item['value'] ?? '').toString();
    }
    companyConfig = map;
  }

  Future<void> refreshCompanyConfig() async {
    await _loadConfigFromLocal();
    notifyListeners();
  }

  Future<void> syncNow({bool forceSnapshot = false}) async {
    if (isSyncing || api.token == null || api.companyId == null) return;
    final companyId = api.companyId!;
    isSyncing = true;
    syncStatusText = 'Syncing...';
    notifyListeners();

    try {
      // 1. Push any queued local edits first
      final queued = await local.getQueuedOps(companyId);
      if (queued.isNotEmpty) {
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
        await api.post('/company/backup-drive');
      }

      // 2. Pull fresh cloud state in 1 fast call
      final boot = await api.get('/sync/bootstrap');
      if (boot['company'] is Map) {
        activeCompany = Map<String, dynamic>.from(boot['company']);
      }
      await local.restoreSnapshotToLocal(companyId, boot);
      await _loadConfigFromLocal();

      // 3. Always update local device backup JSON for crash recovery
      if (activeCompany != null) {
        lastLocalBackupPath = await local.writeLocalBackupSnapshot(companyId, activeCompany!);
      }

      lastSyncedAt = DateTime.now();
      pendingSyncCount = await local.queuedCount(companyId);
      syncStatusText = 'Synced • 10s Auto';
      _dataRevision++;
    } catch (_) {
      pendingSyncCount = await local.queuedCount(companyId);
      syncStatusText = pendingSyncCount > 0 ? 'Offline • $pendingSyncCount queued' : 'Offline • Local Mode';
    } finally {
      isSyncing = false;
      notifyListeners();
    }
  }

  /// Instant local write + local backup + queue for 10s auto-cloud-sync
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
    if (activeCompany != null) {
      lastLocalBackupPath = await local.writeLocalBackupSnapshot(companyId, activeCompany!);
    }
    pendingSyncCount = await local.queuedCount(companyId);
    _dataRevision++;
    notifyListeners();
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
    if (activeCompany != null) {
      lastLocalBackupPath = await local.writeLocalBackupSnapshot(companyId, activeCompany!);
    }
    pendingSyncCount = await local.queuedCount(companyId);
    _dataRevision++;
    notifyListeners();
    unawaited(syncNow());
  }

  Future<void> restoreFromCloud() async {
    if (api.companyId == null) return;
    final res = await api.get('/company/backup/latest');
    final snap = Map<String, dynamic>.from(res['snapshot'] ?? {});
    await local.restoreSnapshotToLocal(api.companyId!, snap);
    await _loadConfigFromLocal();
    if (activeCompany != null) {
      lastLocalBackupPath = await local.writeLocalBackupSnapshot(api.companyId!, activeCompany!);
    }
    lastSyncedAt = DateTime.now();
    _dataRevision++;
    notifyListeners();
  }

  Future<void> restoreFromLocalFile(File file) async {
    if (api.companyId == null) return;
    final raw = await file.readAsString();
    final snap = Map<String, dynamic>.from(jsonDecode(raw));
    await local.restoreSnapshotToLocal(api.companyId!, snap);
    await _loadConfigFromLocal();
    _dataRevision++;
    notifyListeners();
  }

  bool isFeatureEnabled(String key, {bool fallback = false}) {
    final val = companyConfig[key];
    if (val == null) return fallback;
    return val.toLowerCase() == 'yes' || val == 'true' || val == '1';
  }

  String get currencySymbol => (activeCompany?['currency_symbol'] ?? '₹').toString();

  int get decimalPrecision =>
      int.tryParse((activeCompany?['decimal_precision'] ?? 2).toString()) ?? 2;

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

  String formatAmount(num value, {bool withDrCr = false}) {
    final absVal = value.abs().toStringAsFixed(decimalPrecision);
    if (!withDrCr) return '$currencySymbol $absVal';
    final dr = companyConfig['Short_Debit'] ?? '+';
    final cr = companyConfig['Short_Credit'] ?? '-';
    final pos = companyConfig['Short_DrCr_Position'] ?? 'Prefix';
    final tag = value < 0 ? dr : cr;
    if (pos == 'Suffix') return '$currencySymbol $absVal $tag';
    return '$tag $currencySymbol $absVal';
  }
}
