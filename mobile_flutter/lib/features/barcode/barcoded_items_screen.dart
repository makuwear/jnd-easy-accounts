import 'dart:io';
import 'package:excel/excel.dart' as xl;
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:provider/provider.dart';
import '../../core/state/app_state.dart';
import '../../core/theme/app_theme.dart';

class BarcodedItemsBookScreen extends StatefulWidget {
  const BarcodedItemsBookScreen({super.key});

  @override
  State<BarcodedItemsBookScreen> createState() => _BarcodedItemsBookScreenState();
}

class _BarcodedItemsBookScreenState extends State<BarcodedItemsBookScreen> with SingleTickerProviderStateMixin {
  late TabController tabs;
  List<dynamic> items = [];
  int _rev = -1;

  @override
  void initState() {
    super.initState();
    tabs = TabController(length: 3, vsync: this);
  }

  @override
  void dispose() {
    tabs.dispose();
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final rev = context.watch<AppState>().dataRevision;
    if (rev != _rev) {
      _rev = rev;
      _loadLocal();
    }
  }

  Future<void> _loadLocal() async {
    final app = context.read<AppState>();
    final cid = app.api.companyId;
    if (cid == null) return;
    final list = await app.local.getEntities(cid, 'barcoded_item');
    if (mounted) setState(() => items = list);
  }

  Future<void> _importExcel() async {
    try {
      final res = await FilePicker.platform.pickFiles(type: FileType.custom, allowedExtensions: ['xlsx', 'xls']);
      if (res == null || res.files.single.path == null) return;
      final bytes = await File(res.files.single.path!).readAsBytes();
      final excel = xl.Excel.decodeBytes(bytes);
      final app = context.read<AppState>();
      int imported = 0;
      for (final table in excel.tables.keys) {
        final sheet = excel.tables[table]!;
        for (int r = 1; r < sheet.maxRows; r++) {
          final row = sheet.row(r);
          if (row.isEmpty) continue;
          final body = {
            'box_number': row.elementAtOrNull(0)?.value?.toString() ?? '',
            'category_name': row.elementAtOrNull(1)?.value?.toString() ?? '',
            'product_name': row.elementAtOrNull(2)?.value?.toString() ?? '',
            'product_code': row.elementAtOrNull(3)?.value?.toString() ?? '',
            'gross_wt': double.tryParse(row.elementAtOrNull(4)?.value?.toString() ?? '0') ?? 0,
            'stone_wt': double.tryParse(row.elementAtOrNull(5)?.value?.toString() ?? '0') ?? 0,
            'net_wt': double.tryParse(row.elementAtOrNull(6)?.value?.toString() ?? '0') ?? 0,
            'is_sale': false,
          };
          if (body['product_code'].toString().isEmpty && body['product_name'].toString().isEmpty) continue;
          await app.saveEntityLocalFirst(
            entity: 'barcoded_item',
            record: Map<String, dynamic>.from(body),
            pushPayload: body,
          );
          imported++;
        }
        break;
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Imported $imported barcoded items')));
        _loadLocal();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Excel import failed: $e')));
      }
    }
  }

  void _addManualDialog([String? initialCode]) {
    final codeCtrl = TextEditingController(text: initialCode ?? '');
    final nameCtrl = TextEditingController();
    final boxCtrl = TextEditingController();
    final catCtrl = TextEditingController();
    final grossCtrl = TextEditingController(text: '0');
    final stoneCtrl = TextEditingController(text: '0');
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Add Barcoded Item'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: codeCtrl, decoration: const InputDecoration(labelText: 'Product / Barcode *')),
              const SizedBox(height: 8),
              TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Product Name *')),
              const SizedBox(height: 8),
              TextField(controller: catCtrl, decoration: const InputDecoration(labelText: 'Category')),
              const SizedBox(height: 8),
              TextField(controller: boxCtrl, decoration: const InputDecoration(labelText: 'Box Number')),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(child: TextField(controller: grossCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Gross Wt'))),
                  const SizedBox(width: 8),
                  Expanded(child: TextField(controller: stoneCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Stone Wt'))),
                ],
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('CANCEL')),
          ElevatedButton(
            onPressed: () async {
              if (codeCtrl.text.trim().isEmpty || nameCtrl.text.trim().isEmpty) {
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Please enter Product Code and Name.')));
                return;
              }
              final g = double.tryParse(grossCtrl.text) ?? 0;
              final s = double.tryParse(stoneCtrl.text) ?? 0;
              final body = {
                'product_code': codeCtrl.text.trim(),
                'product_name': nameCtrl.text.trim(),
                'category_name': catCtrl.text.trim(),
                'box_number': boxCtrl.text.trim(),
                'gross_wt': g,
                'stone_wt': s,
                'net_wt': (g - s).clamp(0, double.infinity),
                'is_sale': false,
              };
              await context.read<AppState>().saveEntityLocalFirst(
                entity: 'barcoded_item',
                record: Map<String, dynamic>.from(body),
                pushPayload: body,
              );
              if (mounted) Navigator.pop(context);
              _loadLocal();
            },
            child: const Text('SAVE'),
          ),
        ],
      ),
    );
  }

  Widget _buildList(List<dynamic> list) {
    return ListView.separated(
      itemCount: list.length,
      separatorBuilder: (_, __) => const Divider(height: 1),
      itemBuilder: (_, i) {
        final b = Map<String, dynamic>.from(list[i]);
        return ListTile(
          title: Text('${b['product_name']} (${b['product_code']})', style: const TextStyle(fontWeight: FontWeight.bold)),
          subtitle: Text('Box: ${b['box_number'] ?? '-'} | Gross: ${b['gross_wt']} | Stone: ${b['stone_wt']} | Net: ${b['net_wt']}'),
          trailing: Chip(
            label: Text(b['is_sale'] == true ? 'SOLD' : 'IN STOCK', style: const TextStyle(color: Colors.white, fontSize: 11)),
            backgroundColor: b['is_sale'] == true ? AppTheme.debitRed : AppTheme.creditGreen,
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final inStock = items.where((e) => e['is_sale'] != true).toList();
    final sold = items.where((e) => e['is_sale'] == true).toList();
    return Scaffold(
      appBar: LegacyAppBar(
        title: 'Barcoded Items',
        subtitle: 'Inventory & Scanner',
        actions: [
          IconButton(
            icon: const Icon(Icons.qr_code_scanner),
            onPressed: () async {
              final scanned = await Navigator.push<Map<String, dynamic>>(
                context,
                MaterialPageRoute(builder: (_) => const BarcodeScanScreen(selectMode: false)),
              );
              if (scanned != null) _loadLocal();
            },
          ),
          IconButton(icon: const Icon(Icons.upload_file), tooltip: 'Import Excel', onPressed: _importExcel),
        ],
      ),
      body: Column(
        children: [
          Container(
            color: AppTheme.primaryDark,
            child: TabBar(
              controller: tabs,
              indicatorColor: AppTheme.fabAmber,
              labelColor: Colors.white,
              tabs: [
                Tab(text: 'IN STOCK (${inStock.length})'),
                Tab(text: 'SOLD (${sold.length})'),
                Tab(text: 'ALL (${items.length})'),
              ],
            ),
          ),
          Expanded(
            child: TabBarView(
              controller: tabs,
              children: [_buildList(inStock), _buildList(sold), _buildList(items)],
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(onPressed: () => _addManualDialog(), child: const Icon(Icons.add)),
    );
  }
}

class BarcodeScanScreen extends StatefulWidget {
  final bool selectMode;
  const BarcodeScanScreen({super.key, this.selectMode = false});

  @override
  State<BarcodeScanScreen> createState() => _BarcodeScanScreenState();
}

class _BarcodeScanScreenState extends State<BarcodeScanScreen> {
  bool handled = false;

  Future<void> _onCode(String code) async {
    if (handled) return;
    handled = true;
    final app = context.read<AppState>();
    final cid = app.api.companyId;
    if (cid == null) return;
    final all = await app.local.getEntities(cid, 'barcoded_item');
    final match = all.where((e) => (e['product_code'] ?? '').toString().toLowerCase() == code.toLowerCase()).toList();
    if (match.isNotEmpty) {
      if (mounted) Navigator.pop(context, Map<String, dynamic>.from(match.first));
      return;
    }
    final body = {
      'product_code': code,
      'product_name': 'Item $code',
      'gross_wt': 0,
      'stone_wt': 0,
      'net_wt': 0,
      'is_sale': false,
    };
    final id = await app.saveEntityLocalFirst(
      entity: 'barcoded_item',
      record: Map<String, dynamic>.from(body),
      pushPayload: body,
    );
    body['id'] = id;
    if (mounted) Navigator.pop(context, body);
  }

  @override
  Widget build(BuildContext context) {
    final manualCtrl = TextEditingController();
    return Scaffold(
      appBar: const LegacyAppBar(title: 'Scan Barcode'),
      body: Column(
        children: [
          Expanded(
            child: MobileScanner(
              onDetect: (capture) {
                final code = capture.barcodes.firstOrNull?.rawValue;
                if (code != null && code.isNotEmpty) _onCode(code);
              },
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                Expanded(child: TextField(controller: manualCtrl, decoration: const InputDecoration(labelText: 'Or enter barcode manually'))),
                const SizedBox(width: 8),
                ElevatedButton(
                  onPressed: () {
                    if (manualCtrl.text.trim().isNotEmpty) _onCode(manualCtrl.text.trim());
                  },
                  child: const Text('GO'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
