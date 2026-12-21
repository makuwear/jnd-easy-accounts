import 'dart:io';
import 'dart:typed_data';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:provider/provider.dart';
import '../../core/state/app_state.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/safe_cast.dart';
import '../barcode/barcoded_items_screen.dart';

class AllVouchersScreen extends StatefulWidget {
  const AllVouchersScreen({super.key});

  @override
  State<AllVouchersScreen> createState() => _AllVouchersScreenState();
}

class _AllVouchersScreenState extends State<AllVouchersScreen> {
  static const filterTypes = [
    'ALL',
    'Sales',
    'Purchase',
    'Receipt',
    'Payment',
    'Sale Return',
    'Purchase Return',
  ];
  String selectedType = 'ALL';
  String freezeFilter = 'all';
  List<dynamic> allVouchers = [];
  int _rev = -1;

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
    final list = await app.local.getEntities(cid, 'voucher');
    list.sort((a, b) => (b['voucher_date'] ?? '').toString().compareTo((a['voucher_date'] ?? '').toString()));
    if (mounted) setState(() => allVouchers = list);
  }

  Future<void> _printOrShareVoucher(Map<String, dynamic> v) async {
    final app = context.read<AppState>();
    try {
      final vid = toInt(v['id']);
      if (vid > 0) {
        final bytes = await app.api.downloadBytes('/vouchers/$vid/pdf');
        await Printing.layoutPdf(onLayout: (_) async => Uint8List.fromList(bytes));
        return;
      }
    } catch (_) {}

    final doc = pw.Document();
    doc.addPage(
      pw.Page(
        build: (_) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Text('${app.activeCompany?['name'] ?? 'Eazy Accounts'}', style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold)),
            pw.SizedBox(height: 6),
            pw.Text('${v['type']} Voucher #${v['voucher_number'] ?? v['id']}'),
            pw.Text('Date: ${app.formatDate(v['voucher_date'])}'),
            pw.Text('Party: ${v['party_ledger']?['name'] ?? '-'}'),
            pw.Divider(),
            pw.Text('Amount: ${app.formatAmount(v['amount_currency1'])}'),
            if ((v['narration'] ?? '').toString().isNotEmpty) pw.Text('Narration: ${v['narration']}'),
          ],
        ),
      ),
    );
    await Printing.layoutPdf(onLayout: (_) async => doc.save());
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final vouchers = allVouchers.where((v) {
      if (selectedType != 'ALL' && v['type'] != selectedType) return false;
      if (freezeFilter == 'freezed' && v['is_freeze'] != true) return false;
      if (freezeFilter == 'unfreezed' && v['is_freeze'] == true) return false;
      return true;
    }).toList();

    return Scaffold(
      appBar: LegacyAppBar(
        title: (app.activeCompany?['name'] ?? '').toString(),
        subtitle: 'All Vouchers • ${app.syncStatusText}',
        actions: [
          PopupMenuButton<String>(
            color: AppTheme.dashboardMenuBg,
            icon: const Icon(Icons.filter_list),
            onSelected: (v) => setState(() => freezeFilter = v),
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'all', child: Text('All (Freezed & Unfreezed)', style: TextStyle(color: Colors.white))),
              PopupMenuItem(value: 'freezed', child: Text('Freezed Only', style: TextStyle(color: Colors.white))),
              PopupMenuItem(value: 'unfreezed', child: Text('Unfreezed Only', style: TextStyle(color: Colors.white))),
            ],
          ),
        ],
      ),
      body: Column(
        children: [
          Container(
            color: AppTheme.whiteSmoke,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            child: DropdownButtonFormField<String>(
              value: selectedType,
              decoration: const InputDecoration(labelText: 'Voucher Type'),
              items: filterTypes.map((t) => DropdownMenuItem(value: t, child: Text(t))).toList(),
              onChanged: (v) => setState(() => selectedType = v ?? 'ALL'),
            ),
          ),
          Expanded(
            child: vouchers.isEmpty
                ? const Center(child: Text('No vouchers found. Tap + to create one.'))
                : ListView.separated(
                    itemCount: vouchers.length,
                    separatorBuilder: (_, __) => const Divider(height: 1),
                    itemBuilder: (_, i) {
                      final v = Map<String, dynamic>.from(vouchers[i]);
                      final isDebit = ['Sales', 'Payment', 'Purchase Return'].contains(v['type']);
                      final amt = toDouble(v['amount_currency1']);
                      return ListTile(
                        leading: Icon(
                          toBool(v['is_freeze']) ? Icons.lock : Icons.receipt_long,
                          color: toBool(v['is_freeze']) ? AppTheme.gold : AppTheme.primaryDark,
                        ),
                        title: Text('${v['type']} • ${v['party_ledger']?['name'] ?? 'Party'}', style: const TextStyle(fontWeight: FontWeight.bold)),
                        subtitle: Text('${app.formatDate(v['voucher_date'])} | #${v['voucher_number'] ?? v['id']}'),
                        trailing: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              app.formatAmount(amt),
                              style: TextStyle(fontWeight: FontWeight.bold, color: isDebit ? AppTheme.debitRed : AppTheme.creditGreen),
                            ),
                            if ((v['attachments'] as List?)?.isNotEmpty == true)
                              const Icon(Icons.attach_file, size: 14, color: AppTheme.primaryDark),
                          ],
                        ),
                        onTap: () async {
                          await Navigator.push(
                            context,
                            MaterialPageRoute(builder: (_) => AddEditVoucherScreen(initialType: v['type'], existing: v)),
                          );
                          _loadLocal();
                        },
                        onLongPress: () => _showVoucherActions(v),
                      );
                    },
                  ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: _pickNewVoucherType,
        child: const Icon(Icons.add),
      ),
    );
  }

  void _pickNewVoucherType() {
    showModalBottomSheet(
      context: context,
      builder: (_) => SafeArea(
        child: Wrap(
          children: [
            for (final t in ['Sales', 'Purchase', 'Receipt', 'Payment', 'Sale Return', 'Purchase Return'])
              ListTile(
                leading: const Icon(Icons.add_box, color: AppTheme.primaryDark),
                title: Text('$t Voucher'),
                onTap: () async {
                  Navigator.pop(context);
                  await Navigator.push(context, MaterialPageRoute(builder: (_) => AddEditVoucherScreen(initialType: t)));
                  _loadLocal();
                },
              ),
          ],
        ),
      ),
    );
  }

  void _showVoucherActions(Map<String, dynamic> v) {
    final app = context.read<AppState>();
    showModalBottomSheet(
      context: context,
      builder: (_) => SafeArea(
        child: Wrap(
          children: [
            ListTile(
              leading: const Icon(Icons.print),
              title: const Text('PDF / Print / Share'),
              onTap: () {
                Navigator.pop(context);
                _printOrShareVoucher(v);
              },
            ),
            ListTile(
              leading: Icon(v['is_freeze'] == true ? Icons.lock_open : Icons.lock),
              title: Text(v['is_freeze'] == true ? 'Unfreeze Voucher' : 'Freeze Voucher'),
              onTap: () async {
                Navigator.pop(context);
                final vid = toInt(v['id']);
                v['is_freeze'] = !toBool(v['is_freeze']);
                await app.local.upsertEntity(app.api.companyId!, 'voucher', vid, v);
                await app.local.enqueueOp(
                  companyId: app.api.companyId!,
                  entity: 'voucher',
                  action: 'freeze',
                  localId: vid,
                  remoteId: vid > 0 ? vid : null,
                  payload: {},
                );
                app.syncNow();
                _loadLocal();
              },
            ),
            if (!toBool(v['is_freeze']))
              ListTile(
                leading: const Icon(Icons.delete, color: Colors.red),
                title: const Text('Delete Voucher', style: TextStyle(color: Colors.red)),
                onTap: () async {
                  Navigator.pop(context);
                  await app.deleteEntityLocalFirst(entity: 'voucher', id: toInt(v['id']));
                  _loadLocal();
                },
              ),
          ],
        ),
      ),
    );
  }
}

class AddEditVoucherScreen extends StatefulWidget {
  final String initialType;
  final Map<String, dynamic>? initialParty;
  final Map<String, dynamic>? existing;
  final double? initialAmount;
  final DateTime? initialDate;
  final String? initialNarration;
  const AddEditVoucherScreen({
    super.key,
    required this.initialType,
    this.initialParty,
    this.existing,
    this.initialAmount,
    this.initialDate,
    this.initialNarration,
  });

  @override
  State<AddEditVoucherScreen> createState() => _AddEditVoucherScreenState();
}

class _AddEditVoucherScreenState extends State<AddEditVoucherScreen> {
  late String voucherType;
  DateTime voucherDate = DateTime.now();
  int? partyLedgerId;
  int? counterLedgerId;
  final amountCtrl = TextEditingController(text: '0');
  final narrationCtrl = TextEditingController();
  final noteCtrl = TextEditingController();
  final bhavDebitCtrl = TextEditingController(text: '0');
  final bhavCreditCtrl = TextEditingController(text: '0');

  List<dynamic> ledgers = [];
  List<dynamic> itemsMaster = [];
  List<dynamic> boxes = [];
  List<dynamic> partyPrices = [];
  List<Map<String, dynamic>> lineItems = [];
  List<int> selectedBoxIds = [];
  List<int> scannedBarcodeIds = [];
  File? pendingAttachment;
  bool loading = true;
  bool saving = false;

  @override
  void initState() {
    super.initState();
    voucherType = widget.existing?['type']?.toString() ?? widget.initialType;
    if (widget.existing != null) {
      final ex = widget.existing!;
      partyLedgerId = toIntOrNull(ex['party_ledger_id']);
      counterLedgerId = toIntOrNull(ex['voucher_ledger_id']);
      amountCtrl.text = (ex['amount_currency1'] ?? 0).toString();
      narrationCtrl.text = (ex['narration'] ?? '').toString();
      try {
        voucherDate = DateTime.parse(ex['voucher_date'].toString());
      } catch (_) {}
      lineItems = ((ex['items'] as List?) ?? []).map((e) => Map<String, dynamic>.from(e)).toList();
      final notes = (ex['notes'] as List?) ?? [];
      if (notes.isNotEmpty) noteCtrl.text = (notes.first['content'] ?? '').toString();
      final bhavs = (ex['bhav_entries'] as List?) ?? [];
      if (bhavs.isNotEmpty) {
        bhavDebitCtrl.text = (bhavs.first['debit_amount1'] ?? 0).toString();
        bhavCreditCtrl.text = (bhavs.first['credit_amount1'] ?? 0).toString();
      }
      final existingBoxes = (ex['boxes'] as List?) ?? [];
      selectedBoxIds = existingBoxes
          .map((b) => toIntOrNull(b is Map ? (b['box_id'] ?? b['id']) : b))
          .whereType<int>()
          .toList();
      if (selectedBoxIds.isEmpty && ex['box_ids'] is List) {
        selectedBoxIds = (ex['box_ids'] as List).map((b) => toIntOrNull(b)).whereType<int>().toList();
      }
    } else {
      if (widget.initialParty != null) {
        partyLedgerId = toIntOrNull(widget.initialParty!['id']);
      }
      if (widget.initialAmount != null) {
        amountCtrl.text = widget.initialAmount!.toStringAsFixed(2);
      }
      if (widget.initialDate != null) {
        voucherDate = widget.initialDate!;
      }
      if (widget.initialNarration != null) {
        narrationCtrl.text = widget.initialNarration!;
      }
    }
    _bootstrapLocal();
  }

  Future<void> _bootstrapLocal() async {
    try {
      final app = context.read<AppState>();
      final cid = app.api.companyId;
      if (cid == null) return;
      final lAll = await app.local.getEntities(cid, 'ledger');
      final iAll = await app.local.getEntities(cid, 'item');
      final bAll = await app.local.getEntities(cid, 'box');
      final pAll = await app.local.getEntities(cid, 'price_list');

      if (!mounted) return;
      setState(() {
        ledgers = lAll.where((l) => !toBool(l['is_group'])).toList();
        itemsMaster = iAll.where((i) => !toBool(i['is_group'])).toList();
        boxes = bAll;
        if (partyLedgerId == null) {
          final nonSys = ledgers.where((l) => !toBool(l['is_system'])).toList();
          partyLedgerId = toIntOrNull(nonSys.isNotEmpty ? nonSys.first['id'] : (ledgers.isNotEmpty ? ledgers.first['id'] : null));
        }
        if (counterLedgerId == null && ledgers.isNotEmpty) {
          final target = switch (voucherType) {
            'Sales' => 'Sales',
            'Purchase' => 'Purchase',
            'Sale Return' => 'Sale Return',
            'Purchase Return' => 'Purchase Return',
            _ => 'Cash',
          };
          final match = ledgers.firstWhere((l) => l['name'] == target, orElse: () => ledgers.first);
          counterLedgerId = toIntOrNull(match['id']);
        }
        partyPrices = pAll.where((p) => toIntOrNull(p['ledger_id']) == partyLedgerId).toList();
      });
    } catch (_) {
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  void _addLineItemDialog() {
    if (itemsMaster.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Create an item in Stock first.')));
      return;
    }
    Map<String, dynamic> selectedItem = Map<String, dynamic>.from(itemsMaster.first);
    final qtyCtrl = TextEditingController(text: '1');
    final rateCtrl = TextEditingController();
    final extraCtrl = TextEditingController();

    void applyRates(Map<String, dynamic> item) {
      final partyOverride = partyPrices.firstWhere((p) => p['item_id'] == item['id'], orElse: () => null);
      rateCtrl.text = ((partyOverride?['price_currency1']) ?? item['price_currency1'] ?? 0).toString();
      extraCtrl.text = ((partyOverride?['extra_charge_rate1']) ?? item['extra_charge_rate1'] ?? 0).toString();
    }

    applyRates(selectedItem);

    showDialog(
      context: context,
      builder: (_) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          title: const Text('Add Voucher Item'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<int>(
                  value: selectedItem['id'],
                  items: itemsMaster.map((i) => DropdownMenuItem<int>(value: i['id'], child: Text(i['name'].toString()))).toList(),
                  onChanged: (v) {
                    setD(() {
                      selectedItem = Map<String, dynamic>.from(itemsMaster.firstWhere((i) => i['id'] == v));
                      applyRates(selectedItem);
                    });
                  },
                ),
                const SizedBox(height: 8),
                TextField(controller: qtyCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Quantity')),
                const SizedBox(height: 8),
                TextField(controller: rateCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Rate')),
                const SizedBox(height: 8),
                TextField(controller: extraCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Extra Charge Rate')),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('CANCEL')),
            ElevatedButton(
              onPressed: () {
                final qty = double.tryParse(qtyCtrl.text) ?? 0;
                final rate = double.tryParse(rateCtrl.text) ?? 0;
                final extra = double.tryParse(extraCtrl.text) ?? 0;
                final total = qty * rate + qty * extra;
                setState(() {
                  lineItems.add({
                    'item_id': selectedItem['id'],
                    'item_name': selectedItem['name'],
                    'quantity': qty,
                    'rate1': rate,
                    'extra_charge_rate1': extra,
                    'total1': total,
                    'unit_display_name': selectedItem['unit_display_name'] ?? 'gm',
                    'tax_rate': selectedItem['tax_rate'] ?? 0,
                  });
                  _recalcTotal();
                });
                Navigator.pop(ctx);
              },
              child: const Text('ADD'),
            ),
          ],
        ),
      ),
    );
  }

  void _recalcTotal() {
    if (lineItems.isEmpty) return;
    double sum = 0;
    for (final l in lineItems) {
      sum += toDouble(l['total1']).abs();
    }
    amountCtrl.text = sum.toStringAsFixed(2);
  }

  Future<void> _save() async {
    if (toBool(widget.existing?['is_freeze'])) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('This voucher is frozen and cannot be modified. Unfreeze first.')),
      );
      return;
    }
    if (partyLedgerId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select a Party / Account.')),
      );
      return;
    }
    setState(() => saving = true);
    final app = context.read<AppState>();
    final partyObj = ledgers.firstWhere((l) => toIntOrNull(l['id']) == partyLedgerId, orElse: () => {'name': 'Party'});
    final amt = double.tryParse(amountCtrl.text) ?? 0;

    final body = {
      'type': voucherType,
      'voucher_date': voucherDate.toIso8601String(),
      'party_ledger_id': partyLedgerId,
      'voucher_ledger_id': counterLedgerId,
      'amount_currency1': amt,
      'narration': narrationCtrl.text.trim(),
      'items': lineItems,
      if (noteCtrl.text.trim().isNotEmpty) 'note': noteCtrl.text.trim(),
      if ((double.tryParse(bhavDebitCtrl.text) ?? 0) > 0 || (double.tryParse(bhavCreditCtrl.text) ?? 0) > 0)
        'bhav': {
          'debit_amount1': double.tryParse(bhavDebitCtrl.text) ?? 0,
          'credit_amount1': double.tryParse(bhavCreditCtrl.text) ?? 0,
          'bhav_type': voucherType,
          'bhav_date': voucherDate.toIso8601String(),
        },
      if (selectedBoxIds.isNotEmpty) 'box_ids': selectedBoxIds,
      if (scannedBarcodeIds.isNotEmpty) 'barcoded_item_ids': scannedBarcodeIds,
    };

    final localRecord = Map<String, dynamic>.from(body)
      ..['voucher_number'] = widget.existing?['voucher_number'] ?? 'LOCAL-${DateTime.now().millisecondsSinceEpoch % 10000}'
      ..['party_ledger'] = partyObj
      ..['is_freeze'] = widget.existing?['is_freeze'] ?? false;

    final savedId = await app.saveEntityLocalFirst(
      entity: 'voucher',
      existingId: toIntOrNull(widget.existing?['id']),
      record: localRecord,
      pushPayload: body,
    );

    if (pendingAttachment != null) {
      await app.queueVoucherAttachment(savedId, pendingAttachment!);
    }

    if (mounted) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    return Scaffold(
      appBar: LegacyAppBar(
        title: '$voucherType Voucher',
        subtitle: widget.existing == null ? 'New Entry (Instant Save)' : 'Edit #${widget.existing!['voucher_number']}',
        actions: [
          IconButton(
            icon: const Icon(Icons.qr_code_scanner),
            onPressed: () async {
              final scanned = await Navigator.push<Map<String, dynamic>>(
                context,
                MaterialPageRoute(builder: (_) => const BarcodeScanScreen(selectMode: true)),
              );
              if (scanned != null) {
                setState(() {
                  scannedBarcodeIds.add(scanned['id']);
                  lineItems.add({
                    'item_name': scanned['product_name'],
                    'quantity': scanned['net_wt'] ?? 1,
                    'rate1': 0,
                    'total1': 0,
                    'unit_display_name': 'gm',
                  });
                });
              }
            },
          ),
          IconButton(icon: const Icon(Icons.save), onPressed: saving ? null : _save),
        ],
      ),
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(14),
              children: [
                Row(
                  children: [
                    Expanded(
                      child: InputDecorator(
                        decoration: const InputDecoration(labelText: 'Date'),
                        child: InkWell(
                          onTap: () async {
                            final d = await showDatePicker(
                              context: context,
                              initialDate: voucherDate,
                              firstDate: DateTime(2000),
                              lastDate: DateTime(2100),
                            );
                            if (d != null) setState(() => voucherDate = d);
                          },
                          child: Text(app.formatDate(voucherDate)),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        value: voucherType,
                        decoration: const InputDecoration(labelText: 'Type'),
                        items: const ['Sales', 'Purchase', 'Receipt', 'Payment', 'Sale Return', 'Purchase Return']
                            .map((t) => DropdownMenuItem(value: t, child: Text(t)))
                            .toList(),
                        onChanged: (v) => setState(() => voucherType = v ?? voucherType),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<int>(
                  value: ledgers.any((l) => l['id'] == partyLedgerId) ? partyLedgerId : null,
                  decoration: const InputDecoration(labelText: 'Party / Account *'),
                  items: ledgers.map((l) => DropdownMenuItem<int>(value: l['id'], child: Text(l['name'].toString()))).toList(),
                  onChanged: (v) async {
                    setState(() => partyLedgerId = v);
                    final cid = app.api.companyId;
                    if (cid == null) return;
                    final pAll = await app.local.getEntities(cid, 'price_list');
                    if (mounted) setState(() => partyPrices = pAll.where((p) => toIntOrNull(p['ledger_id']) == v).toList());
                  },
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<int>(
                  value: ledgers.any((l) => l['id'] == counterLedgerId) ? counterLedgerId : null,
                  decoration: const InputDecoration(labelText: 'Voucher Account (Cash/Bank/Sales/Purchase)'),
                  items: ledgers.map((l) => DropdownMenuItem<int>(value: l['id'], child: Text(l['name'].toString()))).toList(),
                  onChanged: (v) => setState(() => counterLedgerId = v),
                ),
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('ITEMIZED ENTRIES', style: TextStyle(fontWeight: FontWeight.bold, color: AppTheme.primaryDark)),
                    ElevatedButton.icon(onPressed: _addLineItemDialog, icon: const Icon(Icons.add, size: 18), label: const Text('ADD ITEM')),
                  ],
                ),
                for (int i = 0; i < lineItems.length; i++)
                  Card(
                    child: ListTile(
                      title: Text(lineItems[i]['item_name'].toString()),
                      subtitle: Text('Qty: ${toDouble(lineItems[i]['quantity']).abs()} ${lineItems[i]['unit_display_name'] ?? ''} x ${lineItems[i]['rate1']}'),
                      trailing: IconButton(
                        icon: const Icon(Icons.delete, color: Colors.red),
                        onPressed: () => setState(() {
                          lineItems.removeAt(i);
                          _recalcTotal();
                        }),
                      ),
                    ),
                  ),
                const SizedBox(height: 10),
                TextField(controller: amountCtrl, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: 'Total Amount (${app.currencySymbol})')),
                const SizedBox(height: 10),
                TextField(controller: narrationCtrl, decoration: const InputDecoration(labelText: 'Narration')),
                const SizedBox(height: 10),
                TextField(controller: noteCtrl, decoration: const InputDecoration(labelText: 'Voucher Note')),
                const SizedBox(height: 10),
                if (app.isFeatureEnabled('ShowBhavInVoucher')) ...[
                  Row(
                    children: [
                      Expanded(child: TextField(controller: bhavDebitCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Bhav Debit'))),
                      const SizedBox(width: 8),
                      Expanded(child: TextField(controller: bhavCreditCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Bhav Credit'))),
                    ],
                  ),
                  const SizedBox(height: 10),
                ],
                if (boxes.isNotEmpty)
                  DropdownButtonFormField<int>(
                    value: (selectedBoxIds.isNotEmpty && boxes.any((b) => toIntOrNull(b['id']) == selectedBoxIds.first))
                        ? selectedBoxIds.first
                        : null,
                    decoration: const InputDecoration(labelText: 'Link Box (Optional)'),
                    items: boxes.map((b) => DropdownMenuItem<int>(value: toInt(b['id']), child: Text('${b['box_name']} (${b['gross_wt']}g)'))).toList(),
                    onChanged: (v) => setState(() {
                      selectedBoxIds = v != null ? [v] : [];
                    }),
                  ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    ElevatedButton.icon(
                      icon: const Icon(Icons.attach_file),
                      label: const Text('ATTACH FILE / IMAGE'),
                      onPressed: () async {
                        final res = await FilePicker.platform.pickFiles();
                        if (res != null && res.files.single.path != null) {
                          setState(() => pendingAttachment = File(res.files.single.path!));
                        }
                      },
                    ),
                    const SizedBox(width: 8),
                    IconButton(
                      icon: const Icon(Icons.camera_alt, color: AppTheme.primaryDark),
                      onPressed: () async {
                        final x = await ImagePicker().pickImage(source: ImageSource.camera);
                        if (x != null) setState(() => pendingAttachment = File(x.path));
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                SizedBox(
                  height: 46,
                  child: ElevatedButton(
                    onPressed: saving ? null : _save,
                    child: saving ? const CircularProgressIndicator(color: Colors.white) : const Text('SAVE VOUCHER'),
                  ),
                ),
              ],
            ),
    );
  }
}
