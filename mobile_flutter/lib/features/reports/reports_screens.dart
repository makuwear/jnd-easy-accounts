import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:printing/printing.dart';
import 'package:provider/provider.dart';
import '../../core/state/app_state.dart';
import '../../core/theme/app_theme.dart';
import '../barcode/barcoded_items_screen.dart';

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
    ];

    return Scaffold(
      appBar: LegacyAppBar(title: (app.activeCompany?['name'] ?? '').toString(), subtitle: 'Report'),
      body: ListView.separated(
        padding: const EdgeInsets.all(8),
        itemCount: items.length,
        separatorBuilder: (_, __) => const SizedBox(height: 6),
        itemBuilder: (_, i) {
          final r = items[i];
          return Card(
            elevation: 2,
            child: ListTile(
              leading: Image.asset(r.icon, width: 34, height: 34, errorBuilder: (_, __, ___) => const Icon(Icons.assessment, color: AppTheme.primaryDark)),
              title: Text(r.title, style: const TextStyle(fontWeight: FontWeight.bold, color: AppTheme.primaryDark)),
              trailing: const Icon(Icons.chevron_right),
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
  Map<String, dynamic> summary = {};
  bool loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => loading = true);
    final res = await context.read<AppState>().api.get('/reports/day-summary', query: {
      if (fromDate != null) 'from_date': fromDate!.toIso8601String(),
      if (toDate != null) 'to_date': toDate!.toIso8601String(),
    });
    if (mounted) {
      setState(() {
        vouchers = List<dynamic>.from(res['vouchers'] ?? []);
        summary = Map<String, dynamic>.from(res['summary'] ?? {});
        loading = false;
      });
    }
  }

  Future<void> _exportPdf() async {
    final bytes = await context.read<AppState>().api.downloadBytes('/reports/export-pdf', query: {'type': 'day-summary'});
    await Printing.layoutPdf(onLayout: (_) async => Uint8List.fromList(bytes));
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
                _load();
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
                Text('Dr: ${app.formatAmount((summary['total_debit'] ?? 0) as num)}', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                Text('Cr: ${app.formatAmount((summary['total_credit'] ?? 0) as num)}', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
              ],
            ),
          ),
          Expanded(
            child: loading
                ? const Center(child: CircularProgressIndicator())
                : ListView.separated(
                    itemCount: vouchers.length,
                    separatorBuilder: (_, __) => const Divider(height: 1),
                    itemBuilder: (_, i) {
                      final v = Map<String, dynamic>.from(vouchers[i]);
                      return ListTile(
                        title: Text('${v['type']} • ${v['party_ledger']?['name'] ?? '-'}'),
                        subtitle: Text('${app.formatDate(v['voucher_date'])} | #${v['voucher_number']}'),
                        trailing: Text(app.formatAmount((v['amount_currency1'] ?? 0) as num), style: const TextStyle(fontWeight: FontWeight.bold)),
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
  Map<String, dynamic> data = {};
  bool loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => loading = true);
    final res = await context.read<AppState>().api.get('/reports/book/${widget.bookKey}');
    if (mounted) {
      setState(() {
        data = res;
        loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final rows = List<dynamic>.from(data['rows'] ?? []);
    return Scaffold(
      appBar: LegacyAppBar(title: (app.activeCompany?['name'] ?? '').toString(), subtitle: widget.title),
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                if (data.containsKey('closing_balance'))
                  Container(
                    width: double.infinity,
                    color: AppTheme.tableHeader,
                    padding: const EdgeInsets.all(10),
                    child: Text(
                      'Opening: ${app.formatAmount((data['opening_balance'] ?? 0) as num)}   |   Closing: ${app.formatAmount((data['closing_balance'] ?? 0) as num)}',
                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                    ),
                  )
                else
                  Container(
                    width: double.infinity,
                    color: AppTheme.tableHeader,
                    padding: const EdgeInsets.all(10),
                    child: Text(
                      'Total (${data['count'] ?? 0}): ${app.formatAmount((data['total_amount1'] ?? 0) as num)}',
                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                    ),
                  ),
                Expanded(
                  child: ListView.separated(
                    itemCount: rows.length,
                    separatorBuilder: (_, __) => const Divider(height: 1),
                    itemBuilder: (_, i) {
                      final r = Map<String, dynamic>.from(rows[i]);
                      final amt = (r['amount_currency1'] ?? 0) as num;
                      return ListTile(
                        title: Text(r['party_ledger']?['name']?.toString() ?? r['voucher_type']?.toString() ?? r['type']?.toString() ?? ''),
                        subtitle: Text('${app.formatDate(r['voucher_date'])} | ${r['voucher_number'] ?? ''}'),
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
  Map<String, dynamic> data = {};
  bool loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => loading = true);
    final res = await context.read<AppState>().api.get('/reports/ledger/${widget.ledger['id']}');
    if (mounted) {
      setState(() {
        data = res;
        loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final rows = List<dynamic>.from(data['rows'] ?? []);
    return Scaffold(
      appBar: LegacyAppBar(title: widget.ledger['name'].toString(), subtitle: 'Account Report / Statement'),
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                Container(
                  width: double.infinity,
                  color: AppTheme.tableHeader,
                  padding: const EdgeInsets.all(10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Opening: ${app.formatAmount((data['opening_balance'] ?? 0) as num, withDrCr: true)}', style: const TextStyle(color: Colors.white)),
                      Text('Closing: ${app.formatAmount((data['closing_balance'] ?? 0) as num, withDrCr: true)}', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                    ],
                  ),
                ),
                Expanded(
                  child: ListView.separated(
                    itemCount: rows.length,
                    separatorBuilder: (_, __) => const Divider(height: 1),
                    itemBuilder: (_, i) {
                      final r = Map<String, dynamic>.from(rows[i]);
                      final amt = (r['amount_currency1'] ?? 0) as num;
                      return ListTile(
                        title: Text('${r['voucher_type']} #${r['voucher_number']}'),
                        subtitle: Text('${app.formatDate(r['voucher_date'])} | Bal: ${app.formatAmount((r['running_balance1'] ?? 0) as num, withDrCr: true)}'),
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
  Map<String, dynamic> data = {};
  bool loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final res = await context.read<AppState>().api.get('/reports/stock-register');
    if (mounted) {
      setState(() {
        data = res;
        loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final items = List<dynamic>.from(data['items'] ?? []);
    return Scaffold(
      appBar: const LegacyAppBar(title: 'Stock Register'),
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                Container(
                  width: double.infinity,
                  color: AppTheme.tableHeader,
                  padding: const EdgeInsets.all(10),
                  child: Text(
                    'Gross: ${data['total_gross_qty'] ?? 0} | Nett: ${data['total_nett_qty'] ?? 0} | Value: ${app.formatAmount((data['total_value'] ?? 0) as num)}',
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
                        trailing: Text(app.formatAmount(((it['nett_quantity'] ?? 0) as num) * ((it['price_currency1'] ?? 0) as num))),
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
  Map<String, dynamic> data = {};
  bool loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final res = await context.read<AppState>().api.get('/reports/bhav-book');
    if (mounted) {
      setState(() {
        data = res;
        loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final rows = List<dynamic>.from(data['rows'] ?? []);
    return Scaffold(
      appBar: const LegacyAppBar(title: 'Bhav Book'),
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : ListView.separated(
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
  Map<String, dynamic> data = {};
  bool loading = true;

  @override
  void initState() {
    super.initState();
    tabs = TabController(length: 3, vsync: this);
    _load();
  }

  Future<void> _load() async {
    final res = await context.read<AppState>().api.get('/reports/gst');
    if (mounted) {
      setState(() {
        data = res;
        loading = false;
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
          title: Text('${r['party_name']} (${r['party_gstin'] ?? ''})'),
          subtitle: Text('${r['type']} #${r['voucher_number']} | Taxable: ${app.formatAmount((r['taxable_amount'] ?? 0) as num)}'),
          trailing: Text(app.formatAmount((r[taxKey] ?? 0) as num), style: const TextStyle(fontWeight: FontWeight.bold)),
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
            child: loading
                ? const Center(child: CircularProgressIndicator())
                : TabBarView(
                    controller: tabs,
                    children: [
                      _gstTab(List<dynamic>.from(data['cgst'] ?? []), 'cgst_amount'),
                      _gstTab(List<dynamic>.from(data['sgst'] ?? []), 'sgst_amount'),
                      _gstTab(List<dynamic>.from(data['igst'] ?? []), 'igst_amount'),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}
