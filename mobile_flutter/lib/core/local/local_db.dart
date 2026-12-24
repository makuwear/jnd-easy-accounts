import 'dart:convert';
import 'dart:io';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';
import '../utils/safe_cast.dart';

class LocalDb {
  static final LocalDb instance = LocalDb._();
  LocalDb._();

  static bool useMemoryForTest = false;
  final Map<String, String> _memMeta = {};
  final List<Map<String, dynamic>> _memCompanies = [];
  final Map<String, Map<int, Map<String, dynamic>>> _memEntities = {};
  final List<Map<String, dynamic>> _memQueue = [];

  Database? _db;

  Future<Database> get db async {
    if (_db != null) return _db!;
    final dbDir = await getDatabasesPath();
    final path = p.join(dbDir, 'jnd_eazy_accounts_cache.db');
    _db = await openDatabase(
      path,
      version: 1,
      onCreate: (database, version) async {
        await database.execute('''
          CREATE TABLE companies (
            id INTEGER PRIMARY KEY,
            json_data TEXT NOT NULL
          )
        ''');
        await database.execute('''
          CREATE TABLE entities (
            company_id INTEGER NOT NULL,
            entity_type TEXT NOT NULL,
            id INTEGER NOT NULL,
            json_data TEXT NOT NULL,
            PRIMARY KEY (company_id, entity_type, id)
          )
        ''');
        await database.execute('''
          CREATE INDEX idx_entities_lookup ON entities (company_id, entity_type)
        ''');
        await database.execute('''
          CREATE TABLE sync_queue (
            queue_id INTEGER PRIMARY KEY AUTOINCREMENT,
            company_id INTEGER NOT NULL,
            entity TEXT NOT NULL,
            action TEXT NOT NULL,
            local_id INTEGER,
            remote_id INTEGER,
            payload_json TEXT NOT NULL,
            created_at TEXT NOT NULL
          )
        ''');
        await database.execute('''
          CREATE TABLE meta (
            key TEXT PRIMARY KEY,
            value TEXT
          )
        ''');
      },
    );
    return _db!;
  }

  Future<void> setMeta(String key, String value) async {
    if (useMemoryForTest) {
      _memMeta[key] = value;
      return;
    }
    final d = await db;
    await d.insert('meta', {'key': key, 'value': value}, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<String?> getMeta(String key) async {
    if (useMemoryForTest) return _memMeta[key];
    final d = await db;
    final rows = await d.query('meta', where: 'key = ?', whereArgs: [key], limit: 1);
    return rows.isEmpty ? null : rows.first['value']?.toString();
  }

  Future<void> saveCompanies(List<dynamic> companies) async {
    if (useMemoryForTest) {
      _memCompanies
        ..clear()
        ..addAll(companies.map((c) => Map<String, dynamic>.from(c as Map)));
      return;
    }
    final d = await db;
    await d.transaction((txn) async {
      await txn.delete('companies');
      for (final c in companies) {
        final map = Map<String, dynamic>.from(c as Map);
        await txn.insert('companies', {
          'id': int.parse(map['id'].toString()),
          'json_data': jsonEncode(map),
        });
      }
    });
  }

  Future<List<Map<String, dynamic>>> getCompanies() async {
    if (useMemoryForTest) return _memCompanies.map((e) => Map<String, dynamic>.from(e)).toList();
    final d = await db;
    final rows = await d.query('companies');
    return rows.map((r) => Map<String, dynamic>.from(jsonDecode(r['json_data'].toString()))).toList();
  }

  Future<void> replaceEntities(int companyId, String entityType, List<dynamic> list) async {
    if (useMemoryForTest) {
      final bucket = _memEntities['$companyId:$entityType'] = {};
      for (final item in list) {
        final map = Map<String, dynamic>.from(item as Map);
        final idVal = int.tryParse((map['id'] ?? '').toString()) ?? map.hashCode;
        bucket[idVal] = map;
      }
      return;
    }
    final d = await db;
    await d.transaction((txn) async {
      await txn.delete('entities', where: 'company_id = ? AND entity_type = ?', whereArgs: [companyId, entityType]);
      for (final item in list) {
        final map = Map<String, dynamic>.from(item as Map);
        final idVal = int.tryParse((map['id'] ?? '').toString()) ?? map.hashCode;
        await txn.insert(
          'entities',
          {
            'company_id': companyId,
            'entity_type': entityType,
            'id': idVal,
            'json_data': jsonEncode(map),
          },
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
    });
  }

  Future<void> upsertEntity(int companyId, String entityType, int id, Map<String, dynamic> map) async {
    if (useMemoryForTest) {
      (_memEntities['$companyId:$entityType'] ??= {})[id] = Map<String, dynamic>.from(map);
      return;
    }
    final d = await db;
    await d.insert(
      'entities',
      {
        'company_id': companyId,
        'entity_type': entityType,
        'id': id,
        'json_data': jsonEncode(map),
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> deleteEntity(int companyId, String entityType, int id) async {
    if (useMemoryForTest) {
      _memEntities['$companyId:$entityType']?.remove(id);
      return;
    }
    final d = await db;
    await d.delete(
      'entities',
      where: 'company_id = ? AND entity_type = ? AND id = ?',
      whereArgs: [companyId, entityType, id],
    );
  }

  Future<List<Map<String, dynamic>>> getEntities(int companyId, String entityType) async {
    if (useMemoryForTest) {
      final bucket = _memEntities['$companyId:$entityType'] ?? {};
      return bucket.values.map((e) => Map<String, dynamic>.from(e)).toList();
    }
    final d = await db;
    final rows = await d.query(
      'entities',
      where: 'company_id = ? AND entity_type = ?',
      whereArgs: [companyId, entityType],
    );
    return rows.map((r) => Map<String, dynamic>.from(jsonDecode(r['json_data'].toString()))).toList();
  }

  Future<int> nextTempId() async {
    final current = int.tryParse(await getMeta('next_temp_id') ?? '-1') ?? -1;
    await setMeta('next_temp_id', (current - 1).toString());
    return current;
  }

  Future<void> enqueueOp({
    required int companyId,
    required String entity,
    required String action,
    int? localId,
    int? remoteId,
    required Map<String, dynamic> payload,
  }) async {
    if (useMemoryForTest) {
      _memQueue.add({'queue_id': _memQueue.length + 1, 'company_id': companyId, 'entity': entity, 'action': action, 'local_id': localId, 'remote_id': remoteId, 'payload_json': jsonEncode(payload)});
      return;
    }
    final d = await db;
    await d.insert('sync_queue', {
      'company_id': companyId,
      'entity': entity,
      'action': action,
      'local_id': localId,
      'remote_id': remoteId,
      'payload_json': jsonEncode(payload),
      'created_at': DateTime.now().toIso8601String(),
    });
  }

  Future<List<Map<String, dynamic>>> getQueuedOps([int? companyId]) async {
    if (useMemoryForTest) {
      return companyId == null ? _memQueue : _memQueue.where((q) => q['company_id'] == companyId).toList();
    }
    final d = await db;
    return companyId == null
        ? d.query('sync_queue', orderBy: 'queue_id ASC')
        : d.query('sync_queue', where: 'company_id = ?', whereArgs: [companyId], orderBy: 'queue_id ASC');
  }

  Future<int> queuedCount([int? companyId]) async {
    final ops = await getQueuedOps(companyId);
    return ops.length;
  }

  Future<void> removeQueuedIds(List<int> queueIds) async {
    if (queueIds.isEmpty) return;
    final d = await db;
    final placeholders = List.filled(queueIds.length, '?').join(',');
    await d.delete('sync_queue', where: 'queue_id IN ($placeholders)', whereArgs: queueIds);
  }

  Future<void> clearQueuedForCompany(int companyId) async {
    final d = await db;
    await d.delete('sync_queue', where: 'company_id = ?', whereArgs: [companyId]);
  }

  Future<void> upsertConfigurations(int companyId, Map<String, String> settings) async {
    final existing = await getEntities(companyId, 'configuration');
    final byName = <String, Map<String, dynamic>>{};
    for (final c in existing) {
      final k = (c['name'] ?? '').toString();
      if (k.isNotEmpty) byName[k] = Map<String, dynamic>.from(c);
    }
    for (final entry in settings.entries) {
      final row = byName[entry.key] ?? {'id': entry.key.hashCode, 'name': entry.key, 'category': 'Feature'};
      row['value'] = entry.value;
      byName[entry.key] = row;
    }
    await replaceEntities(companyId, 'configuration', byName.values.toList());
  }

  Future<void> recalculateLocalBalancesAndStock(int companyId) async {
    final ledgers = await getEntities(companyId, 'ledger');
    final items = await getEntities(companyId, 'item');
    final vouchers = await getEntities(companyId, 'voucher');

    final ledgerDelta = <int, double>{};
    final ledgerDelta2 = <int, double>{};
    final ledgerDelta3 = <int, double>{};
    final itemGrossDelta = <int, double>{};
    final itemNettDelta = <int, double>{};

    for (final v in vouchers) {
      final type = (v['type'] ?? '').toString();
      final amt = toDouble(v['amount_currency1']);
      final amt2 = toDouble(v['amount_currency2']);
      final amt3 = toDouble(v['amount_currency3']);
      final isTransfer = type == 'Transfer' || type == 'Bhav';
      final isDebitParty = type == 'Sales' || type == 'Payment' || type == 'Purchase Return';
      final partySign = isTransfer ? 1.0 : (isDebitParty ? 1.0 : -1.0);
      final stockSign = isDebitParty ? -1.0 : 1.0;

      final pId = toIntOrNull(v['party_ledger_id']);
      if (pId != null) {
        ledgerDelta[pId] = (ledgerDelta[pId] ?? 0.0) + partySign * amt;
        ledgerDelta2[pId] = (ledgerDelta2[pId] ?? 0.0) + partySign * amt2;
        ledgerDelta3[pId] = (ledgerDelta3[pId] ?? 0.0) + partySign * amt3;
      }
      final cId = toIntOrNull(v['voucher_ledger_id']);
      if (!isTransfer && cId != null) {
        ledgerDelta[cId] = (ledgerDelta[cId] ?? 0.0) - partySign * amt;
        ledgerDelta2[cId] = (ledgerDelta2[cId] ?? 0.0) - partySign * amt2;
        ledgerDelta3[cId] = (ledgerDelta3[cId] ?? 0.0) - partySign * amt3;
      }

      final vItems = (v['items'] as List?) ?? [];
      for (final rawLine in vItems) {
        if (rawLine is! Map) continue;
        final iid = toIntOrNull(rawLine['item_id']);
        if (iid == null) continue;
        final qty = toDouble(rawLine['quantity']).abs();
        final lessQty = toDouble(rawLine['less_quantity']).abs();
        final isReturn = toBool(rawLine['is_return']);
        final lineSign = isReturn ? -stockSign : stockSign;
        final deltaG = lineSign * qty;
        final deltaN = lineSign * (qty + lessQty);
        itemGrossDelta[iid] = (itemGrossDelta[iid] ?? 0.0) + deltaG;
        itemNettDelta[iid] = (itemNettDelta[iid] ?? 0.0) + deltaN;
      }
    }

    if (useMemoryForTest) {
      for (final l in ledgers) {
        final lid = toIntOrNull(l['id']);
        if (lid == null) continue;
        l['current_balance_currency1'] = toDouble(l['opening_balance_currency1']) + (ledgerDelta[lid] ?? 0.0);
        l['current_balance_currency2'] = toDouble(l['opening_balance_currency2']) + (ledgerDelta2[lid] ?? 0.0);
        l['current_balance_currency3'] = toDouble(l['opening_balance_currency3']) + (ledgerDelta3[lid] ?? 0.0);
        await upsertEntity(companyId, 'ledger', lid, l);
      }
      for (final it in items) {
        final iid = toIntOrNull(it['id']);
        if (iid == null || toBool(it['is_group'])) continue;
        it['gross_quantity'] = toDouble(it['gross_opening_stock']) + (itemGrossDelta[iid] ?? 0.0);
        it['nett_quantity'] = toDouble(it['nett_opening_stock']) + (itemNettDelta[iid] ?? 0.0);
        await upsertEntity(companyId, 'item', iid, it);
      }
      return;
    }

    final d = await db;
    await d.transaction((txn) async {
      final batch = txn.batch();
      for (final l in ledgers) {
        final lid = toIntOrNull(l['id']);
        if (lid == null) continue;
        final open = toDouble(l['opening_balance_currency1']);
        final open2 = toDouble(l['opening_balance_currency2']);
        final open3 = toDouble(l['opening_balance_currency3']);
        l['current_balance_currency1'] = open + (ledgerDelta[lid] ?? 0.0);
        l['current_balance_currency2'] = open2 + (ledgerDelta2[lid] ?? 0.0);
        l['current_balance_currency3'] = open3 + (ledgerDelta3[lid] ?? 0.0);
        batch.insert(
          'entities',
          {'company_id': companyId, 'entity_type': 'ledger', 'id': lid, 'json_data': jsonEncode(l)},
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }

      for (final it in items) {
        final iid = toIntOrNull(it['id']);
        if (iid == null || toBool(it['is_group'])) continue;
        final openG = toDouble(it['gross_opening_stock']);
        final openN = toDouble(it['nett_opening_stock']);
        it['gross_quantity'] = openG + (itemGrossDelta[iid] ?? 0.0);
        it['nett_quantity'] = openN + (itemNettDelta[iid] ?? 0.0);
        batch.insert(
          'entities',
          {'company_id': companyId, 'entity_type': 'item', 'id': iid, 'json_data': jsonEncode(it)},
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
      await batch.commit(noResult: true);
    });
  }

  Future<void> ensureDefaultCompanyBootstrap(int companyId) async {
    final ledgers = await getEntities(companyId, 'ledger');
    if (ledgers.isNotEmpty) return;

    final d = await db;
    await d.transaction((txn) async {
      final batch = txn.batch();
      final sysLedgers = [
        {'id': -900001, 'company_id': companyId, 'name': 'Default', 'under_id': 0, 'is_group': true, 'is_ledger': false, 'is_system': true, 'account_type': '', 'opening_balance_currency1': 0.0, 'current_balance_currency1': 0.0},
        {'id': -900002, 'company_id': companyId, 'name': 'Sales', 'under_id': -900001, 'is_group': false, 'is_ledger': true, 'is_system': true, 'account_type': 'Credit', 'opening_balance_currency1': 0.0, 'current_balance_currency1': 0.0},
        {'id': -900003, 'company_id': companyId, 'name': 'Purchase', 'under_id': -900001, 'is_group': false, 'is_ledger': true, 'is_system': true, 'account_type': 'Debit', 'opening_balance_currency1': 0.0, 'current_balance_currency1': 0.0},
        {'id': -900004, 'company_id': companyId, 'name': 'Cash', 'under_id': -900001, 'is_group': false, 'is_ledger': true, 'is_system': true, 'account_type': 'Credit', 'opening_balance_currency1': 0.0, 'current_balance_currency1': 0.0},
        {'id': -900005, 'company_id': companyId, 'name': 'Bank', 'under_id': -900001, 'is_group': false, 'is_ledger': true, 'is_system': true, 'account_type': 'Debit', 'opening_balance_currency1': 0.0, 'current_balance_currency1': 0.0},
        {'id': -900006, 'company_id': companyId, 'name': 'Purchase Return', 'under_id': -900001, 'is_group': false, 'is_ledger': true, 'is_system': true, 'account_type': 'Credit', 'opening_balance_currency1': 0.0, 'current_balance_currency1': 0.0},
        {'id': -900007, 'company_id': companyId, 'name': 'Sale Return', 'under_id': -900001, 'is_group': false, 'is_ledger': true, 'is_system': true, 'account_type': 'Debit', 'opening_balance_currency1': 0.0, 'current_balance_currency1': 0.0},
      ];
      for (final l in sysLedgers) {
        batch.insert(
          'entities',
          {'company_id': companyId, 'entity_type': 'ledger', 'id': l['id'], 'json_data': jsonEncode(l)},
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
      final units = [
        {'id': -900101, 'company_id': companyId, 'name': 'Gram', 'short_name': 'gm', 'unit_precision': 3},
        {'id': -900102, 'company_id': companyId, 'name': 'Piece', 'short_name': 'pcs', 'unit_precision': 0},
      ];
      for (final u in units) {
        batch.insert(
          'entities',
          {'company_id': companyId, 'entity_type': 'unit', 'id': u['id'], 'json_data': jsonEncode(u)},
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
      await batch.commit(noResult: true);
    });
  }

  Future<void> replaceIdReferences(int companyId, String entityType, int oldId, int newId) async {
    final d = await db;
    final rows = await getEntities(companyId, entityType);
    for (final r in rows) {
      if (toIntOrNull(r['id']) == oldId) {
        r['id'] = newId;
        await d.delete('entities', where: 'company_id = ? AND entity_type = ? AND id = ?', whereArgs: [companyId, entityType, oldId]);
        await upsertEntity(companyId, entityType, newId, r);
      }
    }

    // Also rewrite any pending sync_queue rows still referencing oldId
    final pending = await getQueuedOps(companyId);
    for (final q in pending) {
      var changed = false;
      int? newRemote = q['remote_id'] as int?;
      if (q['entity'] == entityType && (q['local_id'] == oldId || q['remote_id'] == oldId)) {
        newRemote = newId;
        changed = true;
      }
      final payload = Map<String, dynamic>.from(jsonDecode(q['payload_json'].toString()));
      if (entityType == 'ledger') {
        for (final key in ['under_id', 'party_ledger_id', 'voucher_ledger_id', 'ledger_id']) {
          if (toIntOrNull(payload[key]) == oldId) {
            payload[key] = newId;
            changed = true;
          }
        }
      } else if (entityType == 'item') {
        for (final key in ['under_id', 'item_id']) {
          if (toIntOrNull(payload[key]) == oldId) {
            payload[key] = newId;
            changed = true;
          }
        }
        if (payload['items'] is List) {
          for (final row in (payload['items'] as List)) {
            if (row is Map && toIntOrNull(row['item_id']) == oldId) {
              row['item_id'] = newId;
              changed = true;
            }
          }
        }
      } else if (entityType == 'box' && payload['box_ids'] is List) {
        final list = List<dynamic>.from(payload['box_ids']);
        for (int i = 0; i < list.length; i++) {
          if (toIntOrNull(list[i]) == oldId) {
            list[i] = newId;
            changed = true;
          }
        }
        payload['box_ids'] = list;
      } else if (entityType == 'barcoded_item' && payload['barcoded_item_ids'] is List) {
        final list = List<dynamic>.from(payload['barcoded_item_ids']);
        for (int i = 0; i < list.length; i++) {
          if (toIntOrNull(list[i]) == oldId) {
            list[i] = newId;
            changed = true;
          }
        }
        payload['barcoded_item_ids'] = list;
      }
      if (changed) {
        await d.update(
          'sync_queue',
          {'remote_id': newRemote, 'payload_json': jsonEncode(payload)},
          where: 'queue_id = ?',
          whereArgs: [q['queue_id']],
        );
      }
    }
  }

  Future<String> writeLocalBackupSnapshot(int companyId, Map<String, dynamic> company) async {
    final dir = await getApplicationDocumentsDirectory();
    final backupDir = Directory(p.join(dir.path, 'jnd_easy_accounts_backups'));
    if (!await backupDir.exists()) {
      await backupDir.create(recursive: true);
    }

    final snapshot = {
      'exported_at': DateTime.now().toIso8601String(),
      'company': company,
      'configurations': await getEntities(companyId, 'configuration'),
      'ledgers': await getEntities(companyId, 'ledger'),
      'units': await getEntities(companyId, 'unit'),
      'items': await getEntities(companyId, 'item'),
      'price_list': await getEntities(companyId, 'price_list'),
      'boxes': await getEntities(companyId, 'box'),
      'barcoded_items': await getEntities(companyId, 'barcoded_item'),
      'orders': await getEntities(companyId, 'order'),
      'todos': await getEntities(companyId, 'todo'),
      'vouchers': await getEntities(companyId, 'voucher'),
      'bhav_entries': await getEntities(companyId, 'bhav'),
    };

    final filePath = p.join(backupDir.path, 'company_${companyId}_latest_backup.json');
    await File(filePath).writeAsString(jsonEncode(snapshot));
    await setMeta('last_backup_path_$companyId', filePath);
    await setMeta('last_backup_at_$companyId', DateTime.now().toIso8601String());
    return filePath;
  }

  Future<void> restoreSnapshotToLocal(int companyId, Map<String, dynamic> snapshot) async {
    final d = await db;
    final sections = <String, List<dynamic>>{
      'configuration': snapshot['configurations'] as List? ?? [],
      'ledger': snapshot['ledgers'] as List? ?? [],
      'unit': snapshot['units'] as List? ?? [],
      'item': snapshot['items'] as List? ?? [],
      'price_list': snapshot['price_list'] as List? ?? [],
      'box': snapshot['boxes'] as List? ?? [],
      'barcoded_item': snapshot['barcoded_items'] as List? ?? [],
      'order': snapshot['orders'] as List? ?? [],
      'todo': snapshot['todos'] as List? ?? [],
      'voucher': snapshot['vouchers'] as List? ?? [],
      'bhav': snapshot['bhav_entries'] as List? ?? [],
    };
    await d.transaction((txn) async {
      final batch = txn.batch();
      for (final entry in sections.entries) {
        batch.delete('entities', where: 'company_id = ? AND entity_type = ?', whereArgs: [companyId, entry.key]);
        for (final item in entry.value) {
          final map = Map<String, dynamic>.from(item as Map);
          final idVal = int.tryParse((map['id'] ?? '').toString()) ?? map.hashCode;
          batch.insert(
            'entities',
            {'company_id': companyId, 'entity_type': entry.key, 'id': idVal, 'json_data': jsonEncode(map)},
            conflictAlgorithm: ConflictAlgorithm.replace,
          );
        }
      }
      batch.insert('meta', {'key': 'last_sync_at_$companyId', 'value': DateTime.now().toIso8601String()}, conflictAlgorithm: ConflictAlgorithm.replace);
      await batch.commit(noResult: true);
    });
  }
}
