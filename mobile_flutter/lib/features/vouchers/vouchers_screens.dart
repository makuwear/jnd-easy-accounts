import 'dart:io';
import 'dart:typed_data';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:provider/provider.dart';
import '../../core/services/bluetooth_printer_service.dart';
import '../../core/state/app_state.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/safe_cast.dart';
import '../accounts/accounts_screens.dart';
import '../barcode/barcoded_items_screen.dart';

/// Exact @menu/drawer_menu.xml Left Navigation Drawer (Date Range | Voucher Type | Freezed Type)
class VoucherFilterDrawer extends StatelessWidget {
  final String companyName;
  final String dateFilter;
  final String typeFilter;
  final String freezeFilter;
  final bool showBhav;
  final ValueChanged<String> onDateChanged;
  final ValueChanged<String> onTypeChanged;
  final ValueChanged<String> onFreezeChanged;
  final VoidCallback? onPickCustomDateRange;

  const VoucherFilterDrawer({
    super.key,
    required this.companyName,
    required this.dateFilter,
    required this.typeFilter,
    required this.freezeFilter,
    required this.showBhav,
    required this.onDateChanged,
    required this.onTypeChanged,
    required this.onFreezeChanged,
    this.onPickCustomDateRange,
  });

  @override
  Widget build(BuildContext context) {
    Widget itemRow(String label, String asset, IconData fallback, bool selected, VoidCallback onTap) {
      final tint = selected ? const Color(0xFF9AC9D4) : Colors.black87;
      final iconTint = selected ? const Color(0xFF9AC9D4) : Colors.black54;
      return ListTile(
        dense: true,
        visualDensity: const VisualDensity(vertical: -1),
        leading: Image.asset(
          asset,
          width: 22,
          height: 22,
          color: iconTint,
          colorBlendMode: BlendMode.modulate,
          errorBuilder: (_, __, ___) => Icon(fallback, size: 20, color: iconTint),
        ),
        title: Text(label, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w500, color: tint)),
        onTap: () {
          Navigator.pop(context);
          onTap();
        },
      );
    }

    return Drawer(
      backgroundColor: Colors.white,
      child: ListView(
        padding: EdgeInsets.zero,
        children: [
          Container(
            width: double.infinity,
            color: AppTheme.primaryDark,
            padding: EdgeInsets.fromLTRB(16, MediaQuery.of(context).padding.top + 18, 16, 14),
            child: Text(
              companyName,
              style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w400),
            ),
          ),
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 14, 16, 6),
            child: Text('Date Range', style: TextStyle(fontWeight: FontWeight.w500, color: Colors.black54, fontSize: 14)),
          ),
          itemRow("Today's Vouchers", 'assets/icons/ic_todays_voucher_blue.png', Icons.today, dateFilter == 'today', () => onDateChanged('today')),
          if (onPickCustomDateRange != null)
            itemRow('Date Range', 'assets/icons/daterange_blue.png', Icons.schedule, dateFilter == 'all' || dateFilter == 'range', onPickCustomDateRange!),
          itemRow('Last 30 Days', 'assets/icons/thirtydays_blue.png', Icons.history, dateFilter == '30d', () => onDateChanged('30d')),
          itemRow('Last 6 Months', 'assets/icons/sixmonths_blue.png', Icons.sync, dateFilter == '6m', () => onDateChanged('6m')),
          itemRow('Last Year', 'assets/icons/lastyear_blue.png', Icons.restore, dateFilter == '1y', () => onDateChanged('1y')),
          const Divider(height: 16),
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 4, 16, 6),
            child: Text('Voucher Type', style: TextStyle(fontWeight: FontWeight.w500, color: Colors.black54, fontSize: 14)),
          ),
          itemRow('All', 'assets/icons/all_blue.png', Icons.done_all, typeFilter == 'ALL', () => onTypeChanged('ALL')),
          itemRow('Sales', 'assets/icons/sale.png', Icons.point_of_sale, typeFilter == 'Sales', () => onTypeChanged('Sales')),
          itemRow('Purchase', 'assets/icons/purchase.png', Icons.shopping_cart, typeFilter == 'Purchase', () => onTypeChanged('Purchase')),
          itemRow('Receipt', 'assets/icons/receipt.png', Icons.receipt_long, typeFilter == 'Receipt', () => onTypeChanged('Receipt')),
          itemRow('Payment', 'assets/icons/payment.png', Icons.payment, typeFilter == 'Payment', () => onTypeChanged('Payment')),
          itemRow('Purchase Return', 'assets/icons/purchasereturn.png', Icons.assignment_return, typeFilter == 'Purchase Return', () => onTypeChanged('Purchase Return')),
          itemRow('Sale Return', 'assets/icons/salereturn.png', Icons.keyboard_return, typeFilter == 'Sale Return', () => onTypeChanged('Sale Return')),
          itemRow('Transfer', 'assets/icons/transferfilter.png', Icons.swap_horiz, typeFilter == 'Transfer' || typeFilter == 'Bhav', () => onTypeChanged('Transfer')),
          const Divider(height: 16),
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 4, 16, 6),
            child: Text('Freezed Type', style: TextStyle(fontWeight: FontWeight.w500, color: Colors.black54, fontSize: 14)),
          ),
          itemRow('All', 'assets/icons/all_blue.png', Icons.done_all, freezeFilter == 'all', () => onFreezeChanged('all')),
          itemRow('Freezed', 'assets/icons/lock.png', Icons.lock, freezeFilter == 'freezed', () => onFreezeChanged('freezed')),
          itemRow('Unfreezed', 'assets/icons/unlock.png', Icons.lock_open, freezeFilter == 'unfreezed', () => onFreezeChanged('unfreezed')),
        ],
      ),
    );
  }
}

/// Exact FloatingActionMenu (menuNewAllVoucherView / menuVoucherTabView)
class VoucherSpeedDialFab extends StatelessWidget {
  final bool isOpen;
  final bool showBhav;
  final VoidCallback onToggle;
  final ValueChanged<String> onSelectType;

  const VoucherSpeedDialFab({
    super.key,
    required this.isOpen,
    required this.showBhav,
    required this.onToggle,
    required this.onSelectType,
  });

  @override
  Widget build(BuildContext context) {
    final actions = <(String label, String asset, IconData icon)>[
      ('Sales', 'assets/icons/sale1.png', Icons.point_of_sale),
      ('Purchase', 'assets/icons/purchase1.png', Icons.shopping_bag),
      ('Receipt', 'assets/icons/receipt1.png', Icons.call_received),
      ('Payment', 'assets/icons/payment1.png', Icons.payment),
      if (showBhav) ('Transfer', 'assets/icons/transferfilter1.png', Icons.swap_horiz),
      ('Sale Return', 'assets/icons/salereturn1.png', Icons.keyboard_return),
      ('Purchase Return', 'assets/icons/purchasereturn1.png', Icons.assignment_return),
    ];

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        if (isOpen)
          ...actions.map((a) {
            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Material(
                    color: AppTheme.primaryDark,
                    elevation: 3,
                    borderRadius: BorderRadius.circular(14),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: () => onSelectType(a.$1),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                        child: Text(a.$1, style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: Colors.white)),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  FloatingActionButton.small(
                    heroTag: 'fab_${a.$1}',
                    backgroundColor: AppTheme.primaryDark,
                    onPressed: () => onSelectType(a.$1),
                    child: Image.asset(a.$2, width: 20, height: 20, errorBuilder: (_, __, ___) => Icon(a.$3, color: Colors.white, size: 18)),
                  ),
                ],
              ),
            );
          }),
        FloatingActionButton(
          heroTag: 'fab_voucher_main',
          backgroundColor: AppTheme.primaryDark,
          elevation: 8,
          onPressed: onToggle,
          child: isOpen
              ? const Icon(Icons.close, color: Colors.white)
              : Image.asset('assets/icons/plus.png', width: 24, height: 24, color: Colors.white, errorBuilder: (_, __, ___) => const Icon(Icons.add, color: Colors.white)),
        ),
      ],
    );
  }
}

/// Exact customizelistforaccountdetail.xml Voucher Row
class VoucherLegacyRowTile extends StatelessWidget {
  final Map<String, dynamic> voucher;
  final AppState app;
  final bool showPartyName;
  final VoidCallback onTap;
  final VoidCallback onChanged;

  const VoucherLegacyRowTile({
    super.key,
    required this.voucher,
    required this.app,
    this.showPartyName = true,
    required this.onTap,
    required this.onChanged,
  });

  Future<void> _printVoucherPdf(BuildContext context) async {
    try {
      final vid = toInt(voucher['id']);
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
            pw.Text('${voucher['type']} Voucher #${voucher['voucher_number'] ?? voucher['id']}'),
            pw.Text('Date: ${app.formatDate(voucher['voucher_date'])}'),
            pw.Text('Party: ${voucher['party_ledger']?['name'] ?? '-'}'),
            pw.Divider(),
            pw.Text('Amount: ${app.formatAmount(voucher['amount_currency1'])}'),
            if ((voucher['narration'] ?? '').toString().isNotEmpty) pw.Text('Narration: ${voucher['narration']}'),
          ],
        ),
      ),
    );
    await Printing.layoutPdf(onLayout: (_) async => doc.save());
  }

  void _showContextDialog(BuildContext context) {
    final isFrozen = toBool(voucher['is_freeze']);
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: Text('${voucher['type']} • ${voucher['voucher_number'] ?? ''}'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.print, color: AppTheme.primaryDark),
              title: const Text('PDF / Print / Share'),
              onTap: () {
                Navigator.pop(context);
                _printVoucherPdf(context);
              },
            ),
            ListTile(
              leading: Icon(isFrozen ? Icons.lock_open : Icons.lock, color: AppTheme.primaryDark),
              title: Text(isFrozen ? 'Unfreeze' : 'Freeze'),
              onTap: () async {
                Navigator.pop(context);
                final vid = toInt(voucher['id']);
                voucher['is_freeze'] = !isFrozen;
                await app.local.upsertEntity(app.api.companyId!, 'voucher', vid, voucher);
                await app.local.enqueueOp(
                  companyId: app.api.companyId!,
                  entity: 'voucher',
                  action: 'freeze',
                  localId: vid,
                  remoteId: vid > 0 ? vid : null,
                  payload: {},
                );
                app.syncNow();
                onChanged();
              },
            ),
            if (!isFrozen)
              ListTile(
                leading: const Icon(Icons.delete, color: Colors.red),
                title: const Text('Delete', style: TextStyle(color: Colors.red)),
                onTap: () async {
                  Navigator.pop(context);
                  await app.deleteEntityLocalFirst(entity: 'voucher', id: toInt(voucher['id']));
                  onChanged();
                },
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final type = (voucher['type'] ?? '').toString();
    final partyName = (voucher['party_ledger']?['name'] ?? '').toString();
    final title = showPartyName && partyName.isNotEmpty ? '$type: $partyName' : type;
    final isFrozen = toBool(voucher['is_freeze']);
    final amt = toDouble(voucher['amount_currency1']);
    final amt2 = toDouble(voucher['amount_currency2']);
    final isTransfer = type == 'Transfer' || type == 'Bhav';
    final isDebitParty = type == 'Sales' || type == 'Payment' || type == 'Purchase Return';
    final signedVal = isTransfer ? amt : (isDebitParty ? amt.abs() : -amt.abs());
    final displayAmount = (signedVal.abs() < 0.0001 && amt2.abs() >= 0.0001)
        ? LegacyBalance.formatSigned(amt2, app.currency2Symbol, decimals: app.currency2Decimals)
        : LegacyBalance.formatSigned(signedVal, app.currencySymbol, decimals: app.currencyDecimals);
    final displayColor = (signedVal.abs() < 0.0001 && amt2.abs() >= 0.0001)
        ? LegacyBalance.colorFor(amt2)
        : LegacyBalance.colorFor(signedVal);

    final hasItems = (voucher['items'] as List? ?? []).any((e) => !toBool((e as Map?)?['is_return']));
    final hasReturnItems = (voucher['items'] as List? ?? []).any((e) => toBool((e as Map?)?['is_return']));
    final hasBhav = (voucher['bhav_entries'] as List? ?? []).isNotEmpty;
    final hasTax = toDouble(voucher['cgst_amount']) + toDouble(voucher['sgst_amount']) + toDouble(voucher['igst_amount']) > 0;
    final hasAttachment = (voucher['attachments'] as List? ?? []).isNotEmpty || (voucher['narration'] ?? '').toString().isNotEmpty;

    return Container(
      color: isFrozen ? const Color(0x30000000) : Colors.white,
      child: InkWell(
        onTap: onTap,
        onLongPress: () => _showContextDialog(context),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.black),
                    ),
                  ),
                  Text(
                    app.formatDate(voucher['voucher_date']),
                    style: const TextStyle(fontSize: 12, color: Colors.black),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    displayAmount,
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: displayColor),
                  ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (hasTax)
                        Padding(
                          padding: const EdgeInsets.only(right: 4),
                          child: Image.asset('assets/icons/taxicon.png', width: 16, height: 16, errorBuilder: (_, __, ___) => const SizedBox()),
                        ),
                      if (hasBhav)
                        Padding(
                          padding: const EdgeInsets.only(right: 4),
                          child: Image.asset('assets/icons/ic_action_bhav.png', width: 16, height: 16, errorBuilder: (_, __, ___) => const SizedBox()),
                        ),
                      if (hasReturnItems)
                        Padding(
                          padding: const EdgeInsets.only(right: 4),
                          child: Image.asset('assets/icons/returnitemexists.png', width: 16, height: 16, errorBuilder: (_, __, ___) => const SizedBox()),
                        ),
                      if (hasItems)
                        Padding(
                          padding: const EdgeInsets.only(right: 4),
                          child: Image.asset('assets/icons/ic_action_items.png', width: 16, height: 16, errorBuilder: (_, __, ___) => const SizedBox()),
                        ),
                      if (hasAttachment)
                        Image.asset('assets/icons/ic_action_attachments.png', width: 16, height: 16, errorBuilder: (_, __, ___) => const SizedBox()),
                      if (!hasAttachment && !hasItems && !hasReturnItems && !hasBhav && !hasTax)
                        const Icon(Icons.dehaze, size: 16, color: Colors.black26),
                      if (isFrozen)
                        const Padding(
                          padding: EdgeInsets.only(left: 4),
                          child: Icon(Icons.lock, size: 15, color: Colors.black54),
                        ),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Exact 1:1 replica of NewAllVouchersView.java + newallvouchersview.xml
class AllVouchersScreen extends StatefulWidget {
  const AllVouchersScreen({super.key});

  @override
  State<AllVouchersScreen> createState() => _AllVouchersScreenState();
}

class _AllVouchersScreenState extends State<AllVouchersScreen> {
  String typeFilter = 'ALL';
  String dateFilter = 'all';
  String freezeFilter = 'all';
  DateTimeRange? customRange;
  bool searching = false;
  String search = '';
  final searchCtrl = TextEditingController();
  bool fabOpen = false;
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

  Future<void> _pickCustomRange() async {
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
      initialDateRange: customRange,
    );
    if (picked != null && mounted) {
      setState(() {
        customRange = picked;
        dateFilter = 'range';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final showBhav = app.isFeatureEnabled('ShowBhavInVoucher');

    final vouchers = allVouchers.where((v) {
      if (typeFilter != 'ALL') {
        if (typeFilter == 'Transfer') {
          if (v['type'] != 'Transfer' && v['type'] != 'Bhav') return false;
        } else if (v['type'] != typeFilter) {
          return false;
        }
      }
      if (freezeFilter == 'freezed' && !toBool(v['is_freeze'])) return false;
      if (freezeFilter == 'unfreezed' && toBool(v['is_freeze'])) return false;
      if (search.trim().isNotEmpty) {
        final q = search.trim().toLowerCase();
        final party = (v['party_ledger']?['name'] ?? '').toString().toLowerCase();
        final numStr = (v['voucher_number'] ?? '').toString().toLowerCase();
        if (!party.contains(q) && !numStr.contains(q) && !(v['type'] ?? '').toString().toLowerCase().contains(q)) {
          return false;
        }
      }
      if (dateFilter != 'all') {
        try {
          final dt = DateTime.parse(v['voucher_date'].toString());
          if (dateFilter == 'today') {
            final now = DateTime.now();
            if (dt.year != now.year || dt.month != now.month || dt.day != now.day) return false;
          } else if (dateFilter == '30d' && dt.isBefore(DateTime.now().subtract(const Duration(days: 30)))) {
            return false;
          } else if (dateFilter == '6m' && dt.isBefore(DateTime.now().subtract(const Duration(days: 180)))) {
            return false;
          } else if (dateFilter == '1y' && dt.isBefore(DateTime.now().subtract(const Duration(days: 365)))) {
            return false;
          } else if (dateFilter == 'range' && customRange != null) {
            if (dt.isBefore(customRange!.start) || dt.isAfter(customRange!.end.add(const Duration(days: 1)))) return false;
          }
        } catch (_) {}
      }
      return true;
    }).toList();

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: searching
          ? AppBar(
              backgroundColor: AppTheme.primaryDark,
              leading: IconButton(
                icon: const Icon(Icons.arrow_back),
                onPressed: () => setState(() {
                  searching = false;
                  search = '';
                  searchCtrl.clear();
                }),
              ),
              title: TextField(
                controller: searchCtrl,
                autofocus: true,
                style: const TextStyle(color: Colors.white),
                decoration: const InputDecoration(
                  hintText: 'Search Party or Voucher No...',
                  hintStyle: TextStyle(color: Colors.white70),
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                ),
                onChanged: (v) => setState(() => search = v),
              ),
            )
          : LegacyAppBar(
              title: (app.activeCompany?['name'] ?? '').toString(),
              subtitle: "${dateFilter == 'today' ? "Today's Vouchers" : dateFilter} - $typeFilter - ${freezeFilter.toUpperCase()}",
              leading: Builder(
                builder: (ctx) => IconButton(
                  icon: const Icon(Icons.menu, color: Colors.black),
                  onPressed: () => Scaffold.of(ctx).openDrawer(),
                ),
              ),
              actions: [
                IconButton(
                  icon: Image.asset('assets/icons/ic_search_black_24dp.png',
                      color: Colors.black, width: 22, height: 22, errorBuilder: (_, __, ___) => const Icon(Icons.search, color: Colors.black)),
                  onPressed: () => setState(() => searching = true),
                ),
                IconButton(
                  icon: const Icon(Icons.close, color: Colors.black),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
      drawer: VoucherFilterDrawer(
        companyName: (app.activeCompany?['name'] ?? '').toString(),
        dateFilter: dateFilter,
        typeFilter: typeFilter,
        freezeFilter: freezeFilter,
        showBhav: showBhav,
        onDateChanged: (v) => setState(() => dateFilter = v),
        onTypeChanged: (v) => setState(() => typeFilter = v),
        onFreezeChanged: (v) => setState(() => freezeFilter = v),
        onPickCustomDateRange: _pickCustomRange,
      ),
      body: Stack(
        children: [
          Column(
            children: [
              Container(
                color: AppTheme.whiteSmoke,
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                child: Row(
                  children: [
                    Builder(
                      builder: (ctx) => InkWell(
                        onTap: () => Scaffold.of(ctx).openDrawer(),
                        child: Row(
                          children: [
                            const Icon(Icons.filter_alt, size: 18, color: AppTheme.primaryDark),
                            const SizedBox(width: 4),
                            Text('${dateFilter.toUpperCase()} | $typeFilter',
                                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppTheme.primaryDark)),
                          ],
                        ),
                      ),
                    ),
                    const Spacer(),
                    Text(app.syncStatusText, style: const TextStyle(fontSize: 11, color: Colors.black54)),
                  ],
                ),
              ),
              Expanded(
                child: vouchers.isEmpty
                    ? const Center(child: Text('No vouchers match this filter. Tap + to create.'))
                    : ListView.separated(
                        padding: const EdgeInsets.only(bottom: 84),
                        itemCount: vouchers.length,
                        separatorBuilder: (_, __) => const Divider(height: 1),
                        itemBuilder: (_, i) {
                          final v = Map<String, dynamic>.from(vouchers[i]);
                          return VoucherLegacyRowTile(
                            voucher: v,
                            app: app,
                            onTap: () async {
                              await Navigator.push(
                                context,
                                MaterialPageRoute(builder: (_) => AddEditVoucherScreen(initialType: (v['type'] ?? 'Sales').toString(), existing: v)),
                              );
                              _loadLocal();
                            },
                            onChanged: _loadLocal,
                          );
                        },
                      ),
              ),
            ],
          ),
          if (fabOpen)
            Positioned.fill(
              child: GestureDetector(
                onTap: () => setState(() => fabOpen = false),
                child: Container(color: Colors.black54),
              ),
            ),
          Positioned(
            right: 12,
            bottom: 12,
            child: VoucherSpeedDialFab(
              isOpen: fabOpen,
              showBhav: showBhav,
              onToggle: () => setState(() => fabOpen = !fabOpen),
              onSelectType: (t) async {
                setState(() => fabOpen = false);
                await Navigator.push(context, MaterialPageRoute(builder: (_) => AddEditVoucherScreen(initialType: t)));
                _loadLocal();
              },
            ),
          ),
        ],
      ),
    );
  }
}

/// Exact 1:1 replica of AddAndEditVoucher.java + activity_add_and_edit_voucher.xml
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
  String taxMode = 'On Approval'; // exact spinnerForTax values
  DateTime voucherDate = DateTime.now();
  int? partyLedgerId;
  int? counterLedgerId;
  final partySearchCtrl = TextEditingController();
  final amount1Ctrl = TextEditingController(text: '0');
  final amount2Ctrl = TextEditingController(text: '0');
  final amount3Ctrl = TextEditingController(text: '0');
  final discountPctCtrl = TextEditingController();
  final discountAmtCtrl = TextEditingController();
  final receiptPayAmtCtrl = TextEditingController();
  String receiptPayMode = 'Cash';
  final bhavRateCtrl = TextEditingController();
  final bhavFromAmtCtrl = TextEditingController();
  String bhavFromCur = 'Rs';
  String bhavToCur = 'USD';
  final noteCtrl = TextEditingController();

  bool cgstChecked = false;
  bool sgstChecked = false;
  bool igstChecked = false;

  // Accordion section expansion states matching activity_add_and_edit_voucher.xml
  bool showItemSection = false;
  bool showReturnItemSection = false;
  bool showAmountSection = false;
  bool showBhavSection = false;
  bool showReceiptPaySection = false;
  bool showDiscountSection = false;
  bool showTaxSection = false;
  bool showNoteSection = false;
  bool showBoxSection = false;

  List<dynamic> ledgers = [];
  List<dynamic> itemsMaster = [];
  List<dynamic> boxes = [];
  List<dynamic> partyPrices = [];
  List<Map<String, dynamic>> lineItems = [];
  List<Map<String, dynamic>> returnItems = [];
  int? selectedItemRowIndex;
  int? selectedReturnRowIndex;
  int? selectedBoxIndex;
  List<Map<String, dynamic>> selectedBoxes = [];
  List<int> scannedBarcodeIds = [];
  File? pendingAttachment;
  bool loading = true;
  bool saving = false;

  @override
  void initState() {
    super.initState();
    voucherType = widget.existing?['type']?.toString() ?? widget.initialType;
    showAmountSection = voucherType == 'Receipt' || voucherType == 'Payment';
    showItemSection = voucherType == 'Sales' || voucherType == 'Purchase' || voucherType == 'Sale Return' || voucherType == 'Purchase Return';
    showBhavSection = voucherType == 'Bhav' || voucherType == 'Transfer';

    if (widget.existing != null) {
      final ex = widget.existing!;
      taxMode = (ex['tax_mode'] ?? 'On Approval').toString();
      partyLedgerId = toIntOrNull(ex['party_ledger_id']);
      counterLedgerId = toIntOrNull(ex['voucher_ledger_id']);
      amount1Ctrl.text = toDouble(ex['amount_currency1']).toString();
      amount2Ctrl.text = toDouble(ex['amount_currency2']).toString();
      amount3Ctrl.text = toDouble(ex['amount_currency3']).toString();
      final dp = toDouble(ex['discount_percent']);
      final da = toDouble(ex['discount_amount']);
      if (dp > 0) discountPctCtrl.text = dp.toString();
      if (da > 0) discountAmtCtrl.text = da.toString();
      final rpAmt = toDouble(ex['receipt_payment_amount']);
      if (rpAmt > 0) receiptPayAmtCtrl.text = rpAmt.toString();
      receiptPayMode = (ex['receipt_payment_type'] ?? 'Cash').toString();
      noteCtrl.text = (ex['narration'] ?? '').toString();
      if (toDouble(ex['cgst_amount']) > 0) cgstChecked = true;
      if (toDouble(ex['sgst_amount']) > 0) sgstChecked = true;
      if (toDouble(ex['igst_amount']) > 0) igstChecked = true;
      try {
        voucherDate = DateTime.parse(ex['voucher_date'].toString());
      } catch (_) {}
      final existingItems = List<Map<String, dynamic>>.from(
        (ex['items'] as List? ?? []).map((e) => Map<String, dynamic>.from(e as Map)),
      );
      lineItems = existingItems.where((e) => !toBool(e['is_return'])).toList();
      returnItems = existingItems.where((e) => toBool(e['is_return'])).toList();
      if (lineItems.isNotEmpty) showItemSection = true;
      if (returnItems.isNotEmpty) showReturnItemSection = true;
    } else {
      if (widget.initialParty != null) {
        partyLedgerId = toIntOrNull(widget.initialParty!['id']);
        partySearchCtrl.text = (widget.initialParty!['name'] ?? '').toString();
      }
      if (widget.initialAmount != null) amount1Ctrl.text = widget.initialAmount!.toStringAsFixed(2);
      if (widget.initialDate != null) voucherDate = widget.initialDate!;
      if (widget.initialNarration != null) noteCtrl.text = widget.initialNarration!;
    }
    _loadRefs();
  }

  Future<void> _loadRefs() async {
    final app = context.read<AppState>();
    final cid = app.api.companyId;
    if (cid == null) return;
    try {
      final lAll = await app.local.getEntities(cid, 'ledger');
      final iAll = await app.local.getEntities(cid, 'item');
      final bAll = await app.local.getEntities(cid, 'box');
      final pAll = await app.local.getEntities(cid, 'price_list');
      if (!mounted) return;
      setState(() {
        ledgers = lAll.where((l) => !toBool(l['is_group'])).toList()
          ..sort((a, b) => (a['name'] ?? '').toString().compareTo((b['name'] ?? '').toString()));
        itemsMaster = iAll.where((i) => !toBool(i['is_group'])).toList()
          ..sort((a, b) => (a['name'] ?? '').toString().compareTo((b['name'] ?? '').toString()));
        boxes = bAll;
        if (partyLedgerId != null) {
          final p = ledgers.where((l) => toIntOrNull(l['id']) == partyLedgerId).firstOrNull;
          if (p != null && partySearchCtrl.text.isEmpty) {
            partySearchCtrl.text = (p['name'] ?? '').toString();
          }
        }
        if (counterLedgerId == null && ledgers.isNotEmpty) {
          final target = switch (voucherType) {
            'Sales' => 'Sales',
            'Purchase' => 'Purchase',
            'Sale Return' => 'Sale Return',
            'Purchase Return' => 'Purchase Return',
            _ => 'Cash',
          };
          final match = ledgers.where((l) => l['name'] == target).firstOrNull ?? ledgers.first;
          counterLedgerId = toIntOrNull(match['id']);
        }
        partyPrices = partyLedgerId == null
            ? []
            : pAll.where((p) => toIntOrNull(p['ledger_id']) == partyLedgerId).toList();
      });
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  double get itemsSubtotal => lineItems.fold(0.0, (s, r) => s + toDouble(r['total1']).abs());
  double get returnSubtotal => returnItems.fold(0.0, (s, r) => s + toDouble(r['total1']).abs());
  double get rawTaxSum => lineItems.fold(0.0, (s, r) {
        final t = toDouble(r['total1']).abs();
        final tr = toDouble(r['tax_rate']);
        return s + (t * tr / 100.0);
      });
  double get appliedTaxTotal => (cgstChecked || sgstChecked || igstChecked) ? rawTaxSum : 0.0;
  double get cgstVal => cgstChecked ? rawTaxSum / 2.0 : 0.0;
  double get sgstVal => sgstChecked ? rawTaxSum / 2.0 : 0.0;
  double get igstVal => igstChecked ? rawTaxSum : 0.0;
  double get discountVal => double.tryParse(discountAmtCtrl.text.trim()) ?? 0.0;

  double get computedGrandTotal {
    final manualAmt = double.tryParse(amount1Ctrl.text.trim()) ?? 0.0;
    if (lineItems.isEmpty && returnItems.isEmpty) {
      return (manualAmt - discountVal).clamp(0.0, double.infinity);
    }
    return (itemsSubtotal - returnSubtotal - discountVal + appliedTaxTotal).clamp(0.0, double.infinity);
  }

  void _syncAmountFromItems() {
    if (lineItems.isNotEmpty || returnItems.isNotEmpty) {
      amount1Ctrl.text = computedGrandTotal.toStringAsFixed(2);
    }
  }

  Future<void> _openAddItemScreen({required bool isReturn}) async {
    if (itemsMaster.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Please create an item in Stock first.')));
      return;
    }
    final result = await Navigator.push<Map<String, dynamic>>(
      context,
      MaterialPageRoute(
        builder: (_) => _LegacyVoucherAddItemScreen(
          itemsMaster: itemsMaster,
          partyPrices: partyPrices,
        ),
      ),
    );
    if (result != null) {
      setState(() {
        result['is_return'] = isReturn;
        if (isReturn) {
          returnItems.add(result);
          showReturnItemSection = true;
        } else {
          lineItems.add(result);
          showItemSection = true;
        }
        _syncAmountFromItems();
      });
    }
  }

  Future<void> _quickCreateParty() async {
    final created = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => const AddEditLedgerScreen(isGroup: false)),
    );
    if (created == true) {
      await _loadRefs();
    }
  }

  Future<void> _addBoxDialog() async {
    if (boxes.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('No boxes in Box Details yet.')));
      return;
    }
    Map<String, dynamic> picked = Map<String, dynamic>.from(boxes.first);
    final gwCtrl = TextEditingController(text: (picked['gross_wt'] ?? 0).toString());
    await showDialog(
      context: context,
      builder: (_) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          title: const Text('Add Box'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<int>(
                value: toInt(picked['id']),
                items: boxes.map((b) => DropdownMenuItem<int>(value: toInt(b['id']), child: Text((b['box_name'] ?? '').toString()))).toList(),
                onChanged: (v) {
                  setD(() {
                    picked = Map<String, dynamic>.from(boxes.firstWhere((b) => toInt(b['id']) == v));
                    gwCtrl.text = (picked['gross_wt'] ?? 0).toString();
                  });
                },
              ),
              const SizedBox(height: 8),
              TextField(controller: gwCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Gross Wt')),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            ElevatedButton(
              onPressed: () {
                setState(() {
                  selectedBoxes.add({'box_id': toInt(picked['id']), 'box_name': picked['box_name'], 'gross_wt': double.tryParse(gwCtrl.text) ?? 0});
                  showBoxSection = true;
                });
                Navigator.pop(ctx);
              },
              child: const Text('Add'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _save({bool printAfter = false}) async {
    if (partyLedgerId == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Please select an Account Name.')));
      return;
    }
    if (widget.existing != null && toBool(widget.existing!['is_freeze'])) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Freezed voucher cannot be edited.')));
      return;
    }
    setState(() => saving = true);
    final app = context.read<AppState>();
    final combinedItems = [...lineItems, ...returnItems];
    final body = <String, dynamic>{
      'type': voucherType,
      'voucher_date': voucherDate.toIso8601String(),
      'party_ledger_id': partyLedgerId,
      'voucher_ledger_id': counterLedgerId,
      'amount_currency1': computedGrandTotal,
      'amount_currency2': double.tryParse(amount2Ctrl.text.trim()) ?? 0,
      'amount_currency3': double.tryParse(amount3Ctrl.text.trim()) ?? 0,
      'tax_mode': taxMode,
      'tax_type': igstChecked ? 'IGST' : ((cgstChecked || sgstChecked) ? 'CGST/SGST' : ''),
      'cgst_amount': cgstVal,
      'sgst_amount': sgstVal,
      'igst_amount': igstVal,
      'discount_percent': double.tryParse(discountPctCtrl.text.trim()) ?? 0,
      'discount_amount': discountVal,
      'receipt_payment_type': receiptPayMode,
      'receipt_payment_amount': double.tryParse(receiptPayAmtCtrl.text.trim()) ?? 0,
      'narration': noteCtrl.text.trim(),
      'note': noteCtrl.text.trim(),
      'items': combinedItems,
      'box_ids': selectedBoxes.map((b) => {'box_id': b['box_id'], 'gross_wt': b['gross_wt']}).toList(),
      'barcoded_item_ids': scannedBarcodeIds,
      if (bhavRateCtrl.text.trim().isNotEmpty || bhavFromAmtCtrl.text.trim().isNotEmpty)
        'bhav': {
          'debit_amount1': double.tryParse(bhavFromAmtCtrl.text.trim()) ?? 0,
          'credit_amount1': (double.tryParse(bhavFromAmtCtrl.text.trim()) ?? 0) * (double.tryParse(bhavRateCtrl.text.trim()) ?? 1),
          'bhav_type': voucherType,
          'bhav_date': voucherDate.toIso8601String(),
          'narration': '$bhavFromCur -> $bhavToCur @ ${bhavRateCtrl.text}',
        },
    };

    final partyObj = ledgers.where((l) => toIntOrNull(l['id']) == partyLedgerId).firstOrNull ?? {'name': 'Party'};
    final localRecord = Map<String, dynamic>.from(body)
      ..['voucher_number'] = widget.existing?['voucher_number'] ?? 'LOC-${DateTime.now().millisecondsSinceEpoch % 100000}'
      ..['party_ledger'] = {'id': partyLedgerId, 'name': partyObj['name']}
      ..['is_freeze'] = widget.existing?['is_freeze'] ?? false;

    final savedId = await app.saveEntityLocalFirst(
      entity: 'voucher',
      existingId: widget.existing?['id'],
      record: localRecord,
      pushPayload: body,
    );

    if (pendingAttachment != null) {
      await app.queueVoucherAttachment(savedId, pendingAttachment!);
    }

    if (printAfter && mounted) {
      await _printReceiptPdfOrBluetooth(app, partyObj, combinedItems);
    }

    if (mounted) Navigator.pop(context, true);
  }

  Future<void> _printReceiptPdfOrBluetooth(
    AppState app,
    Map<String, dynamic> partyObj,
    List<Map<String, dynamic>> combinedItems, {
    bool preferBluetooth = false,
  }) async {
    final isTransfer = voucherType == 'Transfer' || voucherType == 'Bhav';
    final isDebitParty = voucherType == 'Sales' || voucherType == 'Payment' || voucherType == 'Purchase Return';
    final oldBal = toDouble(partyObj['current_balance_currency1']);
    final signedDelta = isTransfer ? computedGrandTotal : (isDebitParty ? computedGrandTotal : -computedGrandTotal);
    final closingBal = oldBal + signedDelta;

    if (preferBluetooth) {
      final bytes = BluetoothPrinterService.buildVoucherReceiptBytes(
        app: app,
        voucherType: voucherType,
        partyName: (partyObj['name'] ?? 'Party').toString(),
        date: voucherDate,
        items: lineItems,
        returnItems: returnItems,
        totalAmount: signedDelta,
        taxAmount: appliedTaxTotal,
        discountAmount: discountVal,
        oldBal: oldBal,
        closingBal: closingBal,
        note: noteCtrl.text,
      );
      if (await BluetoothPrinterService.isConnected()) {
        try {
          await BluetoothPrinterService.printEscPos(bytes);
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Receipt printed to Bluetooth printer!')));
          }
          return;
        } catch (_) {}
      }
      if (!mounted) return;
      final printed = await BluetoothPrinterService.showPrinterDialog(context, receiptBytes: bytes);
      if (printed || !mounted) return;
    }

    final doc = pw.Document();
    doc.addPage(
      pw.Page(
        build: (_) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Text('${app.activeCompany?['name'] ?? 'Eazy Accounts'}', style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold)),
            pw.Text('$voucherType • $taxMode'),
            pw.Text('Account: ${partyObj['name']}  |  Date: ${app.formatDate(voucherDate.toIso8601String())}'),
            pw.Divider(),
            ...combinedItems.map((it) => pw.Text('${it['item_name']}: ${it['quantity']} x ${it['rate1']} = ${it['total1']}')),
            pw.Divider(),
            pw.Text('Voucher Total: ${LegacyBalance.formatSigned(signedDelta, app.currencySymbol)}', style: pw.TextStyle(fontWeight: pw.FontWeight.bold)),
            pw.Text('Old Bal: ${LegacyBalance.formatSigned(oldBal, app.currencySymbol)}'),
            pw.Text('Closing Bal: ${LegacyBalance.formatSigned(closingBal, app.currencySymbol)}'),
          ],
        ),
      ),
    );
    await Printing.layoutPdf(onLayout: (_) async => doc.save());
  }

  /// Exact collapsible #0987a6 accordion header bar from activity_add_and_edit_voucher.xml
  Widget _accordionHeader({
    required String title,
    required String rightSummary,
    required bool expanded,
    required VoidCallback onTap,
    List<Widget> extraIcons = const [],
  }) {
    return InkWell(
      onTap: onTap,
      child: Container(
        color: AppTheme.primaryDark,
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
          child: Row(
          children: [
            Image.asset(
              expanded ? 'assets/icons/up_arrow.png' : 'assets/icons/down_arrow.png',
              width: 18,
              height: 18,
              color: Colors.white,
              errorBuilder: (_, __, ___) => Icon(expanded ? Icons.keyboard_arrow_up : Icons.keyboard_arrow_down, color: Colors.white, size: 20),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Row(
                children: [
                  Flexible(
                    child: Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.bold),
                    ),
                  ),
                  const SizedBox(width: 4),
                  ...extraIcons,
                ],
              ),
            ),
            const SizedBox(width: 6),
            Text(rightSummary, style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w600)),
          ],
        ),
      ),
    );
  }

  Widget _legacyItemTable({
    required List<Map<String, dynamic>> rows,
    required int? selectedIndex,
    required ValueChanged<int> onSelectRow,
    required String addLabel,
    required String removeLabel,
    required VoidCallback onAdd,
    required VoidCallback onRemove,
  }) {
    Widget cell(String text, {int flex = 1, bool bold = false, Color bg = Colors.transparent}) {
      return Expanded(
        flex: flex,
        child: Container(
          height: 30,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: bg,
            border: Border.all(color: AppTheme.cellBorder, width: 0.7),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 2),
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 11, fontWeight: bold ? FontWeight.bold : FontWeight.normal, color: Colors.black),
          ),
        ),
      );
    }

    final totalQty = rows.fold(0.0, (s, r) => s + toDouble(r['quantity']).abs());
    final totalAmt = rows.fold(0.0, (s, r) => s + toDouble(r['total1']).abs());

    return Column(
      children: [
        // Table Header matching actionbar_taansparent (#330987a6) + cell_border (#1B3280)
        Row(
          children: [
            cell('Item Name', flex: 3, bold: true, bg: AppTheme.actionBarTransparent),
            cell('GW', flex: 1, bold: true, bg: AppTheme.actionBarTransparent),
            cell('LW', flex: 1, bold: true, bg: AppTheme.actionBarTransparent),
            cell('NW', flex: 1, bold: true, bg: AppTheme.actionBarTransparent),
            cell('Rate', flex: 2, bold: true, bg: AppTheme.actionBarTransparent),
            cell('Amount', flex: 2, bold: true, bg: AppTheme.actionBarTransparent),
          ],
        ),
        ...rows.asMap().entries.map((entry) {
          final idx = entry.key;
          final r = entry.value;
          final qty = toDouble(r['quantity']).abs();
          final less = toDouble(r['less_quantity']).abs();
          final net = (qty - less).clamp(0.0, double.infinity);
          final isSel = selectedIndex == idx;
          final bg = isSel ? AppTheme.primary : Colors.white;
          return InkWell(
            onTap: () => onSelectRow(idx),
            child: Row(
              children: [
                cell((r['item_name'] ?? '').toString(), flex: 3, bg: bg),
                cell(qty.toStringAsFixed(2), flex: 1, bg: bg),
                cell(less.toStringAsFixed(2), flex: 1, bg: bg),
                cell(net.toStringAsFixed(2), flex: 1, bg: bg),
                cell(toDouble(r['rate1']).toStringAsFixed(2), flex: 2, bg: bg),
                cell(toDouble(r['total1']).abs().toStringAsFixed(2), flex: 2, bg: bg),
              ],
            ),
          );
        }),
        // Footer row
        Row(
          children: [
            cell('Total', flex: 3, bold: true, bg: AppTheme.actionBarTransparent),
            cell(totalQty.toStringAsFixed(2), flex: 3, bold: true, bg: AppTheme.actionBarTransparent),
            cell(totalAmt.toStringAsFixed(2), flex: 4, bold: true, bg: AppTheme.actionBarTransparent),
          ],
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: InkWell(
                  onTap: onAdd,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 6),
                    child: Text(
                      addLabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: AppTheme.cellBorder, fontWeight: FontWeight.w600, fontSize: 14, decoration: TextDecoration.underline),
                    ),
                  ),
                ),
              ),
              Flexible(
                child: InkWell(
                  onTap: onRemove,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 6),
                    child: Text(
                      removeLabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: selectedIndex != null ? Colors.red : AppTheme.cellBorder,
                        fontWeight: FontWeight.w600,
                        fontSize: 14,
                        decoration: TextDecoration.underline,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final sym = app.currencySymbol;
    final enableGst = app.isFeatureEnabled('EnableGST', fallback: true);
    final showBhav = app.isFeatureEnabled('ShowBhavInVoucher');

    final partyObj = partyLedgerId == null
        ? null
        : ledgers.where((l) => toIntOrNull(l['id']) == partyLedgerId).firstOrNull;
    final oldBal = toDouble(partyObj?['current_balance_currency1']);
    final isTransfer = voucherType == 'Transfer' || voucherType == 'Bhav';
    final isDebitParty = voucherType == 'Sales' || voucherType == 'Payment' || voucherType == 'Purchase Return';
    final signedDelta = isTransfer ? computedGrandTotal : (isDebitParty ? computedGrandTotal : -computedGrandTotal);
    final closingBal = oldBal + signedDelta;

    return Scaffold(
      backgroundColor: Colors.white,
      body: Column(
        children: [
          // Exact 110dp custom #0987a6 Toolbar matching live Add Sales Voucher screenshot
          Container(
            color: AppTheme.primaryDark,
            padding: EdgeInsets.only(top: MediaQuery.of(context).padding.top + 6, left: 10, right: 6, bottom: 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Image.asset('assets/icons/icon4.png', width: 32, height: 32, errorBuilder: (_, __, ___) => const SizedBox()),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            (app.activeCompany?['name'] ?? '').toString(),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w500),
                          ),
                          DropdownButtonHideUnderline(
                            child: DropdownButton<String>(
                              isExpanded: true,
                              isDense: true,
                              value: voucherType,
                              dropdownColor: AppTheme.primaryDark,
                              iconEnabledColor: Colors.white70,
                              style: const TextStyle(color: Colors.white, fontSize: 13),
                              items: const [
                                'Sales',
                                'Purchase',
                                'Receipt',
                                'Payment',
                                'Sale Return',
                                'Purchase Return',
                                'Bhav',
                              ].map((t) => DropdownMenuItem(value: t, child: Text('${widget.existing == null ? "Add" : "Edit"} $t Voucher', overflow: TextOverflow.ellipsis))).toList(),
                              onChanged: (v) {
                                if (v != null) setState(() => voucherType = v);
                              },
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
                      padding: const EdgeInsets.all(4),
                      tooltip: 'Scan Barcode Item',
                      icon: Image.asset('assets/icons/qr_code_scan_icon.png',
                          width: 22, height: 22, errorBuilder: (_, __, ___) => const Icon(Icons.qr_code_scanner, color: Colors.white, size: 20)),
                      onPressed: () async {
                        final bc = await Navigator.push<Map<String, dynamic>>(
                          context,
                          MaterialPageRoute(builder: (_) => const BarcodeScanScreen(selectMode: true)),
                        );
                        if (bc != null) {
                          setState(() {
                            scannedBarcodeIds.add(toInt(bc['id']));
                            lineItems.add({
                              'item_id': null,
                              'item_name': '${bc['product_name']} [${bc['product_code']}]',
                              'quantity': toDouble(bc['net_wt']),
                              'less_quantity': toDouble(bc['stone_wt']),
                              'rate1': 0.0,
                              'extra_charge_rate1': 0.0,
                              'total1': 0.0,
                              'unit_display_name': 'gm',
                              'tax_rate': 0.0,
                            });
                            showItemSection = true;
                            _syncAmountFromItems();
                          });
                        }
                      },
                    ),
                    IconButton(
                      constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
                      padding: const EdgeInsets.all(4),
                      tooltip: 'Bluetooth Receipt Printer',
                      icon: Image.asset('assets/icons/bluetooth_print_button.png',
                          width: 22, height: 22, errorBuilder: (_, __, ___) => const Icon(Icons.bluetooth, color: Colors.white, size: 20)),
                      onPressed: () => _printReceiptPdfOrBluetooth(
                        app,
                        Map<String, dynamic>.from(partyObj ?? {'name': partySearchCtrl.text.isEmpty ? 'Party' : partySearchCtrl.text, 'current_balance_currency1': 0}),
                        [...lineItems, ...returnItems],
                        preferBluetooth: true,
                      ),
                    ),
                    IconButton(
                      constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
                      padding: const EdgeInsets.all(4),
                      tooltip: 'Save',
                      icon: Image.asset('assets/icons/save_button_white.png',
                          width: 22, height: 22, errorBuilder: (_, __, ___) => const Icon(Icons.save, color: Colors.white, size: 20)),
                      onPressed: saving ? null : () => _save(),
                    ),
                    IconButton(
                      constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
                      padding: const EdgeInsets.all(4),
                      tooltip: 'Share / PDF',
                      icon: Image.asset('assets/icons/share_button_white.png',
                          width: 22, height: 22, errorBuilder: (_, __, ___) => const Icon(Icons.share, color: Colors.white, size: 20)),
                      onPressed: saving ? null : () => _save(printAfter: true),
                    ),
                    IconButton(
                      constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
                      padding: const EdgeInsets.all(4),
                      tooltip: 'Close',
                      icon: Image.asset('assets/icons/close_button_white.png',
                          width: 22, height: 22, errorBuilder: (_, __, ___) => const Icon(Icons.close, color: Colors.white, size: 20)),
                      onPressed: () => Navigator.pop(context),
                    ),
                  ],
                ),
                Align(
                  alignment: Alignment.centerRight,
                  child: Container(
                    margin: const EdgeInsets.only(top: 2),
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(3),
                    ),
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<String>(
                        value: taxMode,
                        dropdownColor: AppTheme.primaryDark,
                        iconEnabledColor: Colors.white,
                        isDense: true,
                        style: const TextStyle(color: Colors.white, fontSize: 12.5, fontWeight: FontWeight.w600),
                        items: const ['On Approval', 'On Estimate']
                            .map((m) => DropdownMenuItem(value: m, child: Text(m)))
                            .toList(),
                        onChanged: (v) {
                          if (v != null) {
                            setState(() {
                              taxMode = v;
                              if (v == 'On Estimate') {
                                showTaxSection = true;
                                if (!cgstChecked && !sgstChecked && !igstChecked) {
                                  cgstChecked = true;
                                  sgstChecked = true;
                                }
                              }
                            });
                          }
                        },
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),

          Expanded(
            child: loading
                ? const Center(child: CircularProgressIndicator())
                : ListView(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                    children: [
                      // Account Name (AutoComplete) + Date Row
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Expanded(
                            flex: 6,
                            child: Autocomplete<Map<String, dynamic>>(
                              initialValue: TextEditingValue(text: partySearchCtrl.text),
                              displayStringForOption: (o) => (o['name'] ?? '').toString(),
                              optionsBuilder: (textEditingValue) {
                                final q = textEditingValue.text.trim().toLowerCase();
                                final matches = ledgers
                                    .where((l) => !toBool(l['is_system']))
                                    .map((l) => Map<String, dynamic>.from(l as Map));
                                if (q.isEmpty) return matches;
                                return matches.where((l) => (l['name'] ?? '').toString().toLowerCase().contains(q));
                              },
                              onSelected: (selection) async {
                                setState(() {
                                  partyLedgerId = toIntOrNull(selection['id']);
                                  partySearchCtrl.text = (selection['name'] ?? '').toString();
                                });
                                await _loadRefs();
                              },
                              fieldViewBuilder: (ctx, ctrl, focusNode, onFieldSubmitted) {
                                return TextField(
                                  controller: ctrl,
                                  focusNode: focusNode,
                                  decoration: InputDecoration(
                                    labelText: 'Account Name',
                                    hintText: 'Select Party...',
                                    suffixIcon: IconButton(
                                      icon: const Icon(Icons.person_add, color: AppTheme.primaryDark, size: 20),
                                      tooltip: 'New Account',
                                      onPressed: _quickCreateParty,
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            flex: 4,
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
                              child: InputDecorator(
                                decoration: const InputDecoration(labelText: 'Date'),
                                child: Text(
                                  app.formatDate(voucherDate.toIso8601String()),
                                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),

                      const SizedBox(height: 12),

                      // 1. Item Details Accordion
                      _accordionHeader(
                        title: 'Item Details',
                        rightSummary: lineItems.isEmpty ? 'Nil' : '$sym ${itemsSubtotal.toStringAsFixed(2)}',
                        expanded: showItemSection,
                        extraIcons: [
                          InkWell(
                            onTap: () => _openAddItemScreen(isReturn: false),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 6),
                              child: Image.asset('assets/icons/plus.png', width: 18, height: 18, errorBuilder: (_, __, ___) => const Icon(Icons.add, color: Colors.white, size: 18)),
                            ),
                          ),
                          InkWell(
                            onTap: () async {
                              final bc = await Navigator.push<Map<String, dynamic>>(
                                context,
                                MaterialPageRoute(builder: (_) => const BarcodeScanScreen(selectMode: true)),
                              );
                              if (bc != null) {
                                setState(() {
                                  scannedBarcodeIds.add(toInt(bc['id']));
                                  lineItems.add({
                                    'item_id': null,
                                    'item_name': '${bc['product_name']} [${bc['product_code']}]',
                                    'quantity': toDouble(bc['net_wt']),
                                    'less_quantity': toDouble(bc['stone_wt']),
                                    'rate1': 0.0,
                                    'extra_charge_rate1': 0.0,
                                    'total1': 0.0,
                                    'unit_display_name': 'gm',
                                    'tax_rate': 0.0,
                                  });
                                  showItemSection = true;
                                  _syncAmountFromItems();
                                });
                              }
                            },
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 4),
                              child: Image.asset('assets/icons/qr_code_scan_icon.png', width: 18, height: 18, errorBuilder: (_, __, ___) => const Icon(Icons.qr_code, color: Colors.white, size: 18)),
                            ),
                          ),
                        ],
                        onTap: () => setState(() => showItemSection = !showItemSection),
                      ),
                      if (showItemSection)
                        _legacyItemTable(
                          rows: lineItems,
                          selectedIndex: selectedItemRowIndex,
                          onSelectRow: (idx) => setState(() => selectedItemRowIndex = idx),
                          addLabel: 'Add Item',
                          removeLabel: 'Remove Selected Item',
                          onAdd: () => _openAddItemScreen(isReturn: false),
                          onRemove: () {
                            if (selectedItemRowIndex != null && selectedItemRowIndex! < lineItems.length) {
                              setState(() {
                                lineItems.removeAt(selectedItemRowIndex!);
                                selectedItemRowIndex = null;
                                _syncAmountFromItems();
                              });
                            }
                          },
                        ),

                      const SizedBox(height: 8),

                      // 2. Return Item Details Accordion
                      _accordionHeader(
                        title: 'Return Item Details',
                        rightSummary: returnItems.isEmpty ? 'Nil' : '$sym ${returnSubtotal.toStringAsFixed(2)}',
                        expanded: showReturnItemSection,
                        extraIcons: [
                          InkWell(
                            onTap: () => _openAddItemScreen(isReturn: true),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 6),
                              child: Image.asset('assets/icons/plus.png', width: 18, height: 18, errorBuilder: (_, __, ___) => const Icon(Icons.add, color: Colors.white, size: 18)),
                            ),
                          ),
                        ],
                        onTap: () => setState(() => showReturnItemSection = !showReturnItemSection),
                      ),
                      if (showReturnItemSection)
                        _legacyItemTable(
                          rows: returnItems,
                          selectedIndex: selectedReturnRowIndex,
                          onSelectRow: (idx) => setState(() => selectedReturnRowIndex = idx),
                          addLabel: 'Add Item',
                          removeLabel: 'Remove Selected Item',
                          onAdd: () => _openAddItemScreen(isReturn: true),
                          onRemove: () {
                            if (selectedReturnRowIndex != null && selectedReturnRowIndex! < returnItems.length) {
                              setState(() {
                                returnItems.removeAt(selectedReturnRowIndex!);
                                selectedReturnRowIndex = null;
                                _syncAmountFromItems();
                              });
                            }
                          },
                        ),

                      const SizedBox(height: 8),

                      // 3. Amount Accordion
                      _accordionHeader(
                        title: 'Amount',
                        rightSummary: toDouble(amount1Ctrl.text) == 0 ? 'Nil' : '$sym ${amount1Ctrl.text}',
                        expanded: showAmountSection,
                        onTap: () => setState(() => showAmountSection = !showAmountSection),
                      ),
                      if (showAmountSection)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
                          child: Column(
                            children: [
                              Row(
                                children: [
                                  SizedBox(width: 60, child: Text(sym, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15))),
                                  Expanded(
                                    child: TextField(
                                      controller: amount1Ctrl,
                                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                      onChanged: (_) => setState(() {}),
                                      decoration: const InputDecoration(hintText: '0.00'),
                                    ),
                                  ),
                                ],
                              ),
                              if (app.isFeatureEnabled('AllowMultiCurrency')) ...[
                                const SizedBox(height: 6),
                                Row(
                                  children: [
                                    SizedBox(width: 60, child: Text(app.companyConfig['SC2'] ?? 'C2', style: const TextStyle(fontWeight: FontWeight.bold))),
                                    Expanded(child: TextField(controller: amount2Ctrl, keyboardType: TextInputType.number)),
                                  ],
                                ),
                              ],
                            ],
                          ),
                        ),

                      const SizedBox(height: 8),

                      // 4. Bhav Details Accordion
                      if (showBhav || voucherType == 'Bhav') ...[
                        _accordionHeader(
                          title: 'Bhav Details',
                          rightSummary: bhavFromAmtCtrl.text.isEmpty ? 'Nil' : bhavFromAmtCtrl.text,
                          expanded: showBhavSection,
                          onTap: () => setState(() => showBhavSection = !showBhavSection),
                        ),
                        if (showBhavSection)
                          Padding(
                            padding: const EdgeInsets.all(8),
                            child: Column(
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: TextField(
                                        controller: bhavFromAmtCtrl,
                                        keyboardType: TextInputType.number,
                                        onChanged: (_) => setState(() {}),
                                        decoration: const InputDecoration(labelText: 'From Amount'),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: TextField(
                                        controller: bhavRateCtrl,
                                        keyboardType: TextInputType.number,
                                        onChanged: (_) => setState(() {}),
                                        decoration: const InputDecoration(labelText: 'Bhav Rate'),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                Align(
                                  alignment: Alignment.centerLeft,
                                  child: Text(
                                    'Converted Amount : ${((double.tryParse(bhavFromAmtCtrl.text) ?? 0) * (double.tryParse(bhavRateCtrl.text) ?? 1)).toStringAsFixed(2)}',
                                    style: const TextStyle(fontWeight: FontWeight.bold),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        const SizedBox(height: 8),
                      ],

                      // 5. Receipt / Payment Accordion (exact screenshot title)
                      if (voucherType == 'Sales' || voucherType == 'Purchase') ...[
                        _accordionHeader(
                          title: voucherType == 'Sales' ? 'Receipt' : 'Payment',
                          rightSummary: receiptPayAmtCtrl.text.isEmpty ? 'Nil' : '$sym ${receiptPayAmtCtrl.text}',
                          expanded: showReceiptPaySection,
                          onTap: () => setState(() => showReceiptPaySection = !showReceiptPaySection),
                        ),
                        if (showReceiptPaySection)
                          Padding(
                            padding: const EdgeInsets.all(8),
                            child: Row(
                              children: [
                                Expanded(
                                  child: TextField(
                                    controller: receiptPayAmtCtrl,
                                    keyboardType: TextInputType.number,
                                    onChanged: (_) => setState(() {}),
                                    decoration: InputDecoration(labelText: 'Amount ($sym)'),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: DropdownButtonFormField<String>(
                                    value: receiptPayMode,
                                    decoration: const InputDecoration(labelText: 'Type'),
                                    items: const ['Cash', 'Bank'].map((m) => DropdownMenuItem(value: m, child: Text(m))).toList(),
                                    onChanged: (v) => setState(() => receiptPayMode = v ?? 'Cash'),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        const SizedBox(height: 8),
                      ],

                      // 6. Discount Accordion
                      _accordionHeader(
                        title: 'Discount',
                        rightSummary: discountVal == 0 ? 'Nil' : '$sym ${discountVal.toStringAsFixed(2)}',
                        expanded: showDiscountSection,
                        onTap: () => setState(() => showDiscountSection = !showDiscountSection),
                      ),
                      if (showDiscountSection)
                        Padding(
                          padding: const EdgeInsets.all(8),
                          child: Row(
                            children: [
                              Expanded(
                                child: TextField(
                                  controller: discountPctCtrl,
                                  keyboardType: TextInputType.number,
                                  onChanged: (v) {
                                    final pct = double.tryParse(v) ?? 0;
                                    final base = itemsSubtotal > 0 ? itemsSubtotal : (double.tryParse(amount1Ctrl.text) ?? 0);
                                    discountAmtCtrl.text = (base * pct / 100).toStringAsFixed(2);
                                    setState(() {});
                                  },
                                  decoration: const InputDecoration(labelText: 'Percentage (%)'),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: TextField(
                                  controller: discountAmtCtrl,
                                  keyboardType: TextInputType.number,
                                  onChanged: (_) => setState(() {}),
                                  decoration: const InputDecoration(labelText: 'Amount'),
                                ),
                              ),
                            ],
                          ),
                        ),

                      const SizedBox(height: 8),

                      // 7. GST Accordion (when EnableGST == Yes)
                      if (enableGst) ...[
                        _accordionHeader(
                          title: 'GST',
                          rightSummary: appliedTaxTotal == 0 ? 'Nil' : '$sym ${appliedTaxTotal.toStringAsFixed(2)}',
                          expanded: showTaxSection,
                          onTap: () => setState(() => showTaxSection = !showTaxSection),
                        ),
                        if (showTaxSection)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
                            child: Column(
                              children: [
                                CheckboxListTile(
                                  dense: true,
                                  title: Text('CGST (${cgstVal.toStringAsFixed(2)})'),
                                  value: cgstChecked,
                                  onChanged: (v) => setState(() {
                                    cgstChecked = v ?? false;
                                    sgstChecked = cgstChecked;
                                    if (cgstChecked) igstChecked = false;
                                  }),
                                ),
                                CheckboxListTile(
                                  dense: true,
                                  title: Text('SGST (${sgstVal.toStringAsFixed(2)})'),
                                  value: sgstChecked,
                                  onChanged: (v) => setState(() {
                                    sgstChecked = v ?? false;
                                    cgstChecked = sgstChecked;
                                    if (sgstChecked) igstChecked = false;
                                  }),
                                ),
                                CheckboxListTile(
                                  dense: true,
                                  title: Text('IGST (${igstVal.toStringAsFixed(2)})'),
                                  value: igstChecked,
                                  onChanged: (v) => setState(() {
                                    igstChecked = v ?? false;
                                    if (igstChecked) {
                                      cgstChecked = false;
                                      sgstChecked = false;
                                    }
                                  }),
                                ),
                              ],
                            ),
                          ),
                        const SizedBox(height: 8),
                      ],

                      // Voucher Total / Old Bal / Closing Bal Summary Box
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: AppTheme.whiteSmoke,
                          border: Border.all(color: AppTheme.primaryDark.withValues(alpha: 0.4)),
                        ),
                        child: Column(
                          children: [
                            _balRow('Voucher Total:', LegacyBalance.formatSigned(signedDelta, sym), LegacyBalance.colorFor(signedDelta)),
                            const Divider(height: 8),
                            _balRow('Old Bal:', LegacyBalance.formatSigned(oldBal, sym), LegacyBalance.colorFor(oldBal)),
                            const Divider(height: 8),
                            _balRow('Closing Bal:', LegacyBalance.formatSigned(closingBal, sym), LegacyBalance.colorFor(closingBal)),
                          ],
                        ),
                      ),

                      const SizedBox(height: 8),

                      // 8. Note & Attachments Accordion
                      _accordionHeader(
                        title: 'Note',
                        rightSummary: noteCtrl.text.trim().isEmpty && pendingAttachment == null ? 'Nil' : 'Added',
                        expanded: showNoteSection,
                        onTap: () => setState(() => showNoteSection = !showNoteSection),
                      ),
                      if (showNoteSection)
                        Padding(
                          padding: const EdgeInsets.all(8),
                          child: Column(
                            children: [
                              TextField(controller: noteCtrl, maxLines: 2, decoration: const InputDecoration(labelText: 'Note / Narration')),
                              const SizedBox(height: 6),
                              Row(
                                children: [
                                  ElevatedButton.icon(
                                    onPressed: () async {
                                      final x = await ImagePicker().pickImage(source: ImageSource.gallery);
                                      if (x != null) setState(() => pendingAttachment = File(x.path));
                                    },
                                    icon: const Icon(Icons.photo, size: 16),
                                    label: const Text('Photo'),
                                  ),
                                  const SizedBox(width: 8),
                                  ElevatedButton.icon(
                                    onPressed: () async {
                                      final res = await FilePicker.platform.pickFiles();
                                      if (res != null && res.files.single.path != null) {
                                        setState(() => pendingAttachment = File(res.files.single.path!));
                                      }
                                    },
                                    icon: const Icon(Icons.attach_file, size: 16),
                                    label: const Text('File'),
                                  ),
                                  if (pendingAttachment != null)
                                    const Padding(
                                      padding: EdgeInsets.only(left: 8),
                                      child: Icon(Icons.check_circle, color: Colors.green),
                                    ),
                                ],
                              ),
                            ],
                          ),
                        ),

                      const SizedBox(height: 8),

                      // 9. Box Details Accordion
                      _accordionHeader(
                        title: 'Box',
                        rightSummary: selectedBoxes.isEmpty ? 'Nil' : '${selectedBoxes.length} box',
                        expanded: showBoxSection,
                        onTap: () => setState(() => showBoxSection = !showBoxSection),
                      ),
                      if (showBoxSection)
                        Padding(
                          padding: const EdgeInsets.all(6),
                          child: Column(
                            children: [
                              ...selectedBoxes.asMap().entries.map((e) {
                                final b = e.value;
                                return ListTile(
                                  dense: true,
                                  selected: selectedBoxIndex == e.key,
                                  title: Text((b['box_name'] ?? '').toString()),
                                  trailing: Text('GW: ${b['gross_wt']}'),
                                  onTap: () => setState(() => selectedBoxIndex = e.key),
                                );
                              }),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  TextButton(onPressed: _addBoxDialog, child: const Text('Add Box')),
                                  TextButton(
                                    onPressed: selectedBoxIndex == null
                                        ? null
                                        : () => setState(() {
                                              selectedBoxes.removeAt(selectedBoxIndex!);
                                              selectedBoxIndex = null;
                                            }),
                                    child: const Text('Remove Selected Box'),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      const SizedBox(height: 24),
                    ],
                  ),
          ),
        ],
      ),
    );
  }

  Widget _balRow(String label, String val, Color col) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
        Text(val, style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: col)),
      ],
    );
  }
}

/// Exact 1:1 replica of AddItemView.java + additemview.xml (opened when tapping "Add Item" inside Voucher)
class _LegacyVoucherAddItemScreen extends StatefulWidget {
  final List<dynamic> itemsMaster;
  final List<dynamic> partyPrices;
  const _LegacyVoucherAddItemScreen({required this.itemsMaster, required this.partyPrices});

  @override
  State<_LegacyVoucherAddItemScreen> createState() => _LegacyVoucherAddItemScreenState();
}

class _LegacyVoucherAddItemScreenState extends State<_LegacyVoucherAddItemScreen> {
  Map<String, dynamic>? selectedItem;
  final grossCtrl = TextEditingController();
  final lessCtrl = TextEditingController(text: '0');
  final extraQtyCtrl = TextEditingController();
  final rateCtrl = TextEditingController();
  final extraRateCtrl = TextEditingController(text: '0');
  double nettQty = 0;

  void _pickItemDialog() {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Select Item'),
        content: SizedBox(
          width: double.maxFinite,
          child: ListView.builder(
            shrinkWrap: true,
            itemCount: widget.itemsMaster.length,
            itemBuilder: (_, i) {
              final it = Map<String, dynamic>.from(widget.itemsMaster[i]);
              return ListTile(
                title: Text((it['name'] ?? '').toString()),
                subtitle: Text('Rate: ${it['price_currency1']} | Unit: ${it['unit_display_name'] ?? 'gm'}'),
                onTap: () {
                  Navigator.pop(context);
                  _selectItem(it);
                },
              );
            },
          ),
        ),
      ),
    );
  }

  void _selectItem(Map<String, dynamic> it) {
    final override = widget.partyPrices.where(
      (p) => toIntOrNull(p['item_id']) == toIntOrNull(it['id']),
    ).firstOrNull;
    setState(() {
      selectedItem = it;
      rateCtrl.text = ((override?['price_currency1']) ?? it['price_currency1'] ?? 0).toString();
      extraRateCtrl.text = ((override?['extra_charge_rate1']) ?? it['extra_charge_rate1'] ?? 0).toString();
      _recalcNett();
    });
  }

  void _recalcNett() {
    final g = double.tryParse(grossCtrl.text.trim()) ?? 0;
    final l = double.tryParse(lessCtrl.text.trim()) ?? 0;
    setState(() {
      nettQty = (g - l).clamp(0.0, double.infinity);
      extraQtyCtrl.text = nettQty.toString();
    });
  }

  void _saveItem() {
    if (selectedItem == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Please select an Item first.')));
      return;
    }
    final gross = double.tryParse(grossCtrl.text.trim()) ?? 0;
    final less = double.tryParse(lessCtrl.text.trim()) ?? 0;
    final nett = (gross - less).clamp(0.0, double.infinity);
    final rate = double.tryParse(rateCtrl.text.trim()) ?? 0;
    final extraQty = double.tryParse(extraQtyCtrl.text.trim()) ?? nett;
    final extraRate = double.tryParse(extraRateCtrl.text.trim()) ?? 0;
    final total = nett * rate + extraQty * extraRate;

    Navigator.pop(context, {
      'item_id': selectedItem!['id'],
      'item_name': selectedItem!['name'],
      'quantity': nett,
      'less_quantity': less,
      'rate1': rate,
      'extra_charge_quantity': extraQty,
      'extra_charge_rate1': extraRate,
      'total1': total,
      'unit_display_name': selectedItem!['unit_display_name'] ?? 'gm',
      'tax_rate': selectedItem!['tax_rate'] ?? 0,
    });
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    return Scaffold(
      backgroundColor: AppTheme.formBackground,
      appBar: LegacyAppBar(
        title: (app.activeCompany?['name'] ?? '').toString(),
        subtitle: 'Add Item',
        actions: [
          IconButton(
            tooltip: 'Save',
            icon: Image.asset('assets/icons/save_button_white.png',
                width: 22, height: 22, errorBuilder: (_, __, ___) => const Icon(Icons.save, color: Colors.white)),
            onPressed: _saveItem,
          ),
          IconButton(
            tooltip: 'Cancel',
            icon: Image.asset('assets/icons/close_button_white.png',
                width: 22, height: 22, errorBuilder: (_, __, ___) => const Icon(Icons.close, color: Colors.white)),
            onPressed: () => Navigator.pop(context),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
        children: [
          // Card 1: Item Name* + [Select] button
          LegacyFormCard(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    const Text('Item Name', style: TextStyle(fontWeight: FontWeight.bold)),
                    const SizedBox(width: 4),
                    Image.asset('assets/icons/star.png', width: 9, height: 9, errorBuilder: (_, __, ___) => const Text('*', style: TextStyle(color: Colors.red))),
                  ],
                ),
                ElevatedButton(
                  onPressed: _pickItemDialog,
                  child: Text(selectedItem == null ? 'Select' : (selectedItem!['name'] ?? 'Select').toString()),
                ),
              ],
            ),
          ),

          // Card 2: Currency + Unit
          LegacyFormCard(
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('Currency', style: TextStyle(fontWeight: FontWeight.bold)),
                    Text(app.currencySymbol, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('Unit', style: TextStyle(fontWeight: FontWeight.bold)),
                    Text((selectedItem?['unit_display_name'] ?? '-').toString(), style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                  ],
                ),
              ],
            ),
          ),

          // Card 3: Gross Quantity, Less Quantity, Nett Quantity, Rate
          LegacyFormCard(
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('Gross Quantity', style: TextStyle(fontWeight: FontWeight.bold)),
                    SizedBox(
                      width: 150,
                      child: TextField(
                        controller: grossCtrl,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        onChanged: (_) => _recalcNett(),
                        decoration: const InputDecoration(hintText: '0.00'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('Less Quantity', style: TextStyle(fontWeight: FontWeight.bold)),
                    SizedBox(
                      width: 150,
                      child: TextField(
                        controller: lessCtrl,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        onChanged: (_) => _recalcNett(),
                        decoration: const InputDecoration(hintText: '0.00'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('Nett Quantity', style: TextStyle(fontWeight: FontWeight.bold)),
                    SizedBox(
                      width: 150,
                      child: Text(nettQty.toStringAsFixed(3), style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: Colors.black)),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('Rate', style: TextStyle(fontWeight: FontWeight.bold)),
                    SizedBox(
                      width: 150,
                      child: TextField(
                        controller: rateCtrl,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        decoration: const InputDecoration(hintText: '0.00'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          // Card 4: Extra Charge Layout
          if (app.isFeatureEnabled('ShowExtraChargeRate', fallback: true))
            LegacyFormCard(
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('Quantity', style: TextStyle(fontWeight: FontWeight.bold)),
                      SizedBox(
                        width: 150,
                        child: TextField(controller: extraQtyCtrl, keyboardType: const TextInputType.numberWithOptions(decimal: true)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      const Expanded(child: Text('Extra Charge Rate', style: TextStyle(fontWeight: FontWeight.bold))),
                      SizedBox(
                        width: 150,
                        child: TextField(controller: extraRateCtrl, keyboardType: const TextInputType.numberWithOptions(decimal: true)),
                      ),
                    ],
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
