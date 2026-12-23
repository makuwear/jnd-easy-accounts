import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:provider/provider.dart';
import '../../core/state/app_state.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/safe_cast.dart';
import '../barcode/barcoded_items_screen.dart';
import '../tally/tally_screen.dart';

class ReportsMenuScreen extends StatelessWidget {
  const ReportsMenuScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final items = <_ReportItem>[
      _ReportItem('Day Summary', 'assets/icons/daysummery1.png', () => Navigator.push(context, MaterialPageRoute(builder: (_) => const DaySummaryScreen()))),
      _ReportItem('Cash Book', 'assets/icons/cashbook1.png', () => Navigator.push(context, MaterialPageRoute(builder: (_) => const BookReportScreen(bookKey: 'cash', title: 'Cash Book')))),
      _ReportItem('Bank Book', 'assets/icons/cashbook1.png', () => Navigator.push(context, MaterialPageRoute(builder: (_) => const BookReportScreen(bookKey: 'bank', title: 'Bank Book')))),
      _ReportItem('Sales Book', 'assets/icons/cashbook1.png', () => Navigator.push(context, MaterialPageRoute(builder: (_) => const BookReportScreen(bookKey: 'sales', title: 'Sales Book')))),
      _ReportItem('Purchase Book', 'assets/icons/cashbook1.png', () => Navigator.push(context, MaterialPageRoute(builder: (_) => const BookReportScreen(bookKey: 'purchase', title: 'Purchase Book')))),
      _ReportItem('Sale Return Book', 'assets/icons/cashbook1.png', () => Navigator.push(context, MaterialPageRoute(builder: (_) => const BookReportScreen(bookKey: 'sale-return', title: 'Sale Return Book')))),
      _ReportItem('Purchase Return Book', 'assets/icons/cashbook1.png', () => Navigator.push(context, MaterialPageRoute(builder: (_) => const BookReportScreen(bookKey: 'purchase-return', title: 'Purchase Return Book')))),
      _ReportItem('Stock Register', 'assets/icons/new_stock_icon1.png', () => Navigator.push(context, MaterialPageRoute(builder: (_) => const StockRegisterScreen()))),
      _ReportItem('Bhav Book', 'assets/icons/bhavbook.png', () => Navigator.push(context, MaterialPageRoute(builder: (_) => const BhavBookScreen()))),
      _ReportItem('GST Report (CGST/SGST/IGST)', 'assets/icons/cashbook1.png', () => Navigator.push(context, MaterialPageRoute(builder: (_) => const GstReportScreen()))),
      _ReportItem('Barcoded Items Report', 'assets/icons/cashbook1.png', () => Navigator.push(context, MaterialPageRoute(builder: (_) => const BarcodedItemsBookScreen()))),
      _ReportItem('AI Tally (PDF / Image)', 'assets/icons/cashbook1.png', () => Navigator.push(context, MaterialPageRoute(builder: (_) => const TallyScreen()))),
    ];

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: LegacyAppBar(title: (app.activeCompany?['name'] ?? '').toString(), subtitle: 'Report'),
      body: ListView.builder(
        padding: const EdgeInsets.all(6),
        itemCount: items.length,
        itemBuilder: (_, i) {
          final r = items[i];
          return Card(
            elevation: 2,
            margin: const EdgeInsets.symmetric(horizontal: 4, vertical: 3),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
            child: ListTile(
              dense: true,
              leading: Image.asset(r.icon, width: 28, height: 28, errorBuilder: (_, __, ___) => const Icon(Icons.assessment, color: AppTheme.primaryDark)),
              title: Text(r.title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: Colors.black)),
              onTap: r.onTap,
            ),
          );
        },
      ),
    );
  }
}

class _ReportItem {
  final String title;
  final String icon;
  final VoidCallback onTap;
  _ReportItem(this.title, this.icon, this.onTap);
}

class DaySummaryScreen extends StatefulWidget {
  const DaySummaryScreen({super.key});

  @override
  State<DaySummaryScreen> createState() => _DaySummaryScreenState();
}

class _DaySummaryScreenState extends State<DaySummaryScreen> {
  DateTime? fromDate;
  DateTime? toDate;
  List<dynamic> vouchers = [];
  double totalDr = 0;
  double totalCr = 0;

  @override
  void initState() {
    super.initState();
    _loadLocal();
  }

  Future<void> _loadLocal() async {
    final app = context.read<AppState>();
    final cid = app.api.companyId;
    if (cid == null) return;
    final all = await app.local.getEntities(cid, 'voucher');
    final filtered = all.where((v) {
      try {
        final dt = DateTime.parse(v['voucher_date'].toString());
        if (fromDate != null && dt.isBefore(DateTime(fromDate!.year, fromDate!.month, fromDate!.day))) return false;
        if (toDate != null && dt.isAfter(DateTime(toDate!.year, toDate!.month, toDate!.day, 23, 59, 59))) return false;
      } catch (_) {}
      return true;
    }).toList()
      ..sort((a, b) => (b['voucher_date'] ?? '').toString().compareTo((a['voucher_date'] ?? '').toString()));

    double dr = 0;
    double cr = 0;
    for (final v in filtered) {
      final amt = toDouble(v['amount_currency1']);
      if (['Sales', 'Payment', 'Purchase Return'].contains(v['type'])) {
        dr += amt;
      } else {
        cr += amt;
      }
    }
    if (mounted) {
      setState(() {
        vouchers = filtered;
        totalDr = dr;
        totalCr = cr;
      });
    }
  }

  Future<void> _exportPdf() async {
    final app = context.read<AppState>();
    try {
      final bytes = await app.api.downloadBytes('/reports/export-pdf', query: {'type': 'day-summary'});
      await Printing.layoutPdf(onLayout: (_) async => Uint8List.fromList(bytes));
      return;
    } catch (_) {}

    final doc = pw.Document();
    doc.addPage(
      pw.MultiPage(
        build: (_) => [
          pw.Text('${app.activeCompany?['name'] ?? 'Eazy Accounts'} - DAY SUMMARY',
              style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold)),
          pw.SizedBox(height: 6),
          pw.Text('Dr: ${app.formatAmount(totalDr)}   Cr: ${app.formatAmount(totalCr)}'),
          pw.Divider(),
          for (final v in vouchers)
            pw.Text(
              '${app.formatDate(v['voucher_date'])} | ${v['type']} #${v['voucher_number'] ?? v['id']} | '
              '${v['party_ledger']?['name'] ?? '-'} | ${app.formatAmount(v['amount_currency1'])}',
              style: const pw.TextStyle(fontSize: 10),
            ),
        ],
      ),
    );
    await Printing.layoutPdf(onLayout: (_) async => doc.save());
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    return Scaffold(
      appBar: LegacyAppBar(
        title: (app.activeCompany?['name'] ?? '').toString(),
        subtitle: 'Day Summary',
        actions: [
          IconButton(icon: const Icon(Icons.picture_as_pdf), onPressed: _exportPdf),
          IconButton(
            icon: const Icon(Icons.date_range),
            onPressed: () async {
              final r = await showDateRangePicker(context: context, firstDate: DateTime(2000), lastDate: DateTime(2100));
              if (r != null) {
                fromDate = r.start;
                toDate = r.end;
                _loadLocal();
              }
            },
          ),
        ],
      ),
      body: Column(
        children: [
          Container(
            color: AppTheme.tableHeader,
            padding: const EdgeInsets.all(10),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('Dr: ${app.formatAmount(totalDr)}', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                Text('Cr: ${app.formatAmount(totalCr)}', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
              ],
            ),
          ),
          Expanded(
            child: ListView.separated(
              itemCount: vouchers.length,
              separatorBuilder: (_, __) => const Divider(height: 1),
              itemBuilder: (_, i) {
                final v = Map<String, dynamic>.from(vouchers[i]);
                return ListTile(
                  title: Text('${v['type']} • ${v['party_ledger']?['name'] ?? '-'}'),
                  subtitle: Text('${app.formatDate(v['voucher_date'])} | #${v['voucher_number']}'),
                  trailing: Text(app.formatAmount(v['amount_currency1']), style: const TextStyle(fontWeight: FontWeight.bold)),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class BookReportScreen extends StatefulWidget {
  final String bookKey;
  final String title;
  const BookReportScreen({super.key, required this.bookKey, required this.title});

  @override
  State<BookReportScreen> createState() => _BookReportScreenState();
}

class _BookReportScreenState extends State<BookReportScreen> {
  List<dynamic> rows = [];
  double totalAmt = 0;

  @override
  void initState() {
    super.initState();
    _loadLocal();
  }

  Future<void> _loadLocal() async {
    final app = context.read<AppState>();
    final cid = app.api.companyId;
    if (cid == null) return;
    final all = await app.local.getEntities(cid, 'voucher');
    final typeMap = {
      'sales': 'Sales',
      'purchase': 'Purchase',
      'sale-return': 'Sale Return',
      'purchase-return': 'Purchase Return',
    };

    List<dynamic> filtered;
    if (widget.bookKey == 'cash' || widget.bookKey == 'bank') {
      filtered = all.where((v) => v['type'] == 'Payment' || v['type'] == 'Receipt').toList();
    } else {
      final target = typeMap[widget.bookKey];
      filtered = target == null ? all : all.where((v) => v['type'] == target).toList();
    }
    filtered.sort((a, b) => (b['voucher_date'] ?? '').toString().compareTo((a['voucher_date'] ?? '').toString()));
    final sum = filtered.fold<double>(0, (s, v) => s + toDouble(v['amount_currency1']));
    if (mounted) {
      setState(() {
        rows = filtered;
        totalAmt = sum;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    return Scaffold(
      appBar: LegacyAppBar(title: (app.activeCompany?['name'] ?? '').toString(), subtitle: widget.title),
      body: Column(
        children: [
          Container(
            width: double.infinity,
            color: AppTheme.tableHeader,
            padding: const EdgeInsets.all(10),
            child: Text(
              'Total (${rows.length}): ${app.formatAmount(totalAmt)}',
              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
            ),
          ),
          Expanded(
            child: ListView.separated(
              itemCount: rows.length,
              separatorBuilder: (_, __) => const Divider(height: 1),
              itemBuilder: (_, i) {
                final r = Map<String, dynamic>.from(rows[i]);
                final amt = toDouble(r['amount_currency1']);
                return ListTile(
                  title: Text(r['party_ledger']?['name']?.toString() ?? r['type']?.toString() ?? ''),
                  subtitle: Text('${app.formatDate(r['voucher_date'])} | #${r['voucher_number'] ?? ''}'),
                  trailing: Text(app.formatAmount(amt, withDrCr: true), style: const TextStyle(fontWeight: FontWeight.bold)),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class LedgerStatementScreen extends StatefulWidget {
  final Map<String, dynamic> ledger;
  const LedgerStatementScreen({super.key, required this.ledger});

  @override
  State<LedgerStatementScreen> createState() => _LedgerStatementScreenState();
}

class _LedgerStatementScreenState extends State<LedgerStatementScreen> {
  List<Map<String, dynamic>> rows = [];
  double opening = 0;
  double closing = 0;

  @override
  void initState() {
    super.initState();
    _loadLocal();
  }

  Future<void> _loadLocal() async {
    final app = context.read<AppState>();
    final cid = app.api.companyId;
    if (cid == null) return;
    final allVouchers = await app.local.getEntities(cid, 'voucher');
    final ledgerId = toIntOrNull(widget.ledger['id']);
    opening = toDouble(widget.ledger['opening_balance_currency1']);
    final matched = allVouchers.where((v) {
      final pId = toIntOrNull(v['party_ledger_id']);
      final cId = toIntOrNull(v['voucher_ledger_id']);
      return pId == ledgerId || cId == ledgerId;
    }).toList()
      ..sort((a, b) => (a['voucher_date'] ?? '').toString().compareTo((b['voucher_date'] ?? '').toString()));

    double running = opening;
    final built = <Map<String, dynamic>>[];
    for (final v in matched) {
      final amt = toDouble(v['amount_currency1']);
      final isDebitParty = ['Sales', 'Payment', 'Purchase Return'].contains(v['type']);
      final pId = toIntOrNull(v['party_ledger_id']);
      final cId = toIntOrNull(v['voucher_ledger_id']);
      double signed = 0;
      if (pId == ledgerId) signed += isDebitParty ? -amt : amt;
      if (cId == ledgerId) signed += isDebitParty ? amt : -amt;
      running += signed;
      built.add({
        'voucher_type': v['type'],
        'voucher_number': v['voucher_number'] ?? v['id'],
        'voucher_date': v['voucher_date'],
        'amount_currency1': signed,
        'running_balance1': running,
      });
    }
    if (mounted) {
      setState(() {
        rows = built.reversed.toList();
        closing = running;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    return Scaffold(
      appBar: LegacyAppBar(title: widget.ledger['name'].toString(), subtitle: 'Account Report / Statement'),
      body: Column(
        children: [
          Container(
            width: double.infinity,
            color: AppTheme.tableHeader,
            padding: const EdgeInsets.all(10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Opening: ${app.formatAmount(opening, withDrCr: true)}', style: const TextStyle(color: Colors.white)),
                Text('Closing: ${app.formatAmount(closing, withDrCr: true)}', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
              ],
            ),
          ),
          Expanded(
            child: ListView.separated(
              itemCount: rows.length,
              separatorBuilder: (_, __) => const Divider(height: 1),
              itemBuilder: (_, i) {
                final r = rows[i];
                final amt = toDouble(r['amount_currency1']);
                return ListTile(
                  title: Text('${r['voucher_type']} #${r['voucher_number']}'),
                  subtitle: Text('${app.formatDate(r['voucher_date'])} | Bal: ${app.formatAmount(r['running_balance1'], withDrCr: true)}'),
                  trailing: Text(
                    app.formatAmount(amt, withDrCr: true),
                    style: TextStyle(fontWeight: FontWeight.bold, color: amt < 0 ? AppTheme.debitRed : AppTheme.creditGreen),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class StockRegisterScreen extends StatefulWidget {
  const StockRegisterScreen({super.key});

  @override
  State<StockRegisterScreen> createState() => _StockRegisterScreenState();
}

class _StockRegisterScreenState extends State<StockRegisterScreen> {
  List<dynamic> items = [];
  double totalGross = 0;
  double totalNett = 0;
  double totalVal = 0;

  @override
  void initState() {
    super.initState();
    _loadLocal();
  }

  Future<void> _loadLocal() async {
    final app = context.read<AppState>();
    final cid = app.api.companyId;
    if (cid == null) return;
    final all = await app.local.getEntities(cid, 'item');
    final list = all.where((i) => i['is_group'] != true).toList();
    double g = 0, n = 0, v = 0;
    for (final it in list) {
      final gq = toDouble(it['gross_quantity']);
      final nq = toDouble(it['nett_quantity']);
      final pr = toDouble(it['price_currency1']);
      g += gq;
      n += nq;
      v += nq * pr;
    }
    if (mounted) {
      setState(() {
        items = list;
        totalGross = g;
        totalNett = n;
        totalVal = v;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    return Scaffold(
      appBar: const LegacyAppBar(title: 'Stock Register'),
      body: Column(
        children: [
          Container(
            width: double.infinity,
            color: AppTheme.tableHeader,
            padding: const EdgeInsets.all(10),
            child: Text(
              'Gross: ${totalGross.toStringAsFixed(3)} | Nett: ${totalNett.toStringAsFixed(3)} | Value: ${app.formatAmount(totalVal)}',
              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
            ),
          ),
          Expanded(
            child: ListView.separated(
              itemCount: items.length,
              separatorBuilder: (_, __) => const Divider(height: 1),
              itemBuilder: (_, i) {
                final it = Map<String, dynamic>.from(items[i]);
                return ListTile(
                  title: Text(it['name'].toString(), style: const TextStyle(fontWeight: FontWeight.bold)),
                  subtitle: Text('Gross: ${it['gross_quantity']} | Nett: ${it['nett_quantity']} ${it['unit_display_name'] ?? ''}'),
                  trailing: Text(app.formatAmount(toDouble(it['nett_quantity']) * toDouble(it['price_currency1']))),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class BhavBookScreen extends StatefulWidget {
  const BhavBookScreen({super.key});

  @override
  State<BhavBookScreen> createState() => _BhavBookScreenState();
}

class _BhavBookScreenState extends State<BhavBookScreen> {
  List<dynamic> rows = [];

  @override
  void initState() {
    super.initState();
    _loadLocal();
  }

  Future<void> _loadLocal() async {
    final app = context.read<AppState>();
    final cid = app.api.companyId;
    if (cid == null) return;
    final list = await app.local.getEntities(cid, 'bhav');
    if (mounted) setState(() => rows = list);
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    return Scaffold(
      appBar: const LegacyAppBar(title: 'Bhav Book'),
      body: ListView.separated(
        itemCount: rows.length,
        separatorBuilder: (_, __) => const Divider(height: 1),
        itemBuilder: (_, i) {
          final b = Map<String, dynamic>.from(rows[i]);
          return ListTile(
            title: Text('${b['bhav_type']} • ${b['party']?['name'] ?? '-'}'),
            subtitle: Text(app.formatDate(b['bhav_date'])),
            trailing: Text('Dr: ${b['debit_amount1']} | Cr: ${b['credit_amount1']}'),
          );
        },
      ),
    );
  }
}

class GstReportScreen extends StatefulWidget {
  const GstReportScreen({super.key});

  @override
  State<GstReportScreen> createState() => _GstReportScreenState();
}

class _GstReportScreenState extends State<GstReportScreen> with SingleTickerProviderStateMixin {
  late TabController tabs;
  List<dynamic> cgst = [];
  List<dynamic> sgst = [];
  List<dynamic> igst = [];

  @override
  void initState() {
    super.initState();
    tabs = TabController(length: 3, vsync: this);
    _loadLocal();
  }

  @override
  void dispose() {
    tabs.dispose();
    super.dispose();
  }

  Future<void> _loadLocal() async {
    final app = context.read<AppState>();
    final cid = app.api.companyId;
    if (cid == null) return;
    final all = await app.local.getEntities(cid, 'voucher');
    if (mounted) {
      setState(() {
        cgst = all.where((v) => toDouble(v['cgst_amount']) > 0).toList();
        sgst = all.where((v) => toDouble(v['sgst_amount']) > 0).toList();
        igst = all.where((v) => toDouble(v['igst_amount']) > 0).toList();
      });
    }
  }

  Widget _gstTab(List<dynamic> rows, String taxKey) {
    final app = context.watch<AppState>();
    if (rows.isEmpty) return const Center(child: Text('No GST entries.'));
    return ListView.separated(
      itemCount: rows.length,
      separatorBuilder: (_, __) => const Divider(height: 1),
      itemBuilder: (_, i) {
        final r = Map<String, dynamic>.from(rows[i]);
        return ListTile(
          title: Text('${r['party_ledger']?['name'] ?? '-'} (${r['party_ledger']?['gstin_no'] ?? ''})'),
          subtitle: Text('${r['type']} #${r['voucher_number']} | Taxable: ${app.formatAmount(r['taxable_amount'])}'),
          trailing: Text(app.formatAmount(r[taxKey]), style: const TextStyle(fontWeight: FontWeight.bold)),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const LegacyAppBar(title: 'GST Report'),
      body: Column(
        children: [
          Container(
            color: AppTheme.primaryDark,
            child: TabBar(
              controller: tabs,
              indicatorColor: AppTheme.fabAmber,
              labelColor: Colors.white,
              tabs: const [Tab(text: 'CGST'), Tab(text: 'SGST'), Tab(text: 'IGST')],
            ),
          ),
          Expanded(
            child: TabBarView(
              controller: tabs,
              children: [
                _gstTab(cgst, 'cgst_amount'),
                _gstTab(sgst, 'sgst_amount'),
                _gstTab(igst, 'igst_amount'),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
