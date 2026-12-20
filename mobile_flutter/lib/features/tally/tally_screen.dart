import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:provider/provider.dart';
import '../../core/state/app_state.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/safe_cast.dart';
import '../vouchers/vouchers_screens.dart';

class TallyScreen extends StatefulWidget {
  final Map<String, dynamic>? initialLedger;
  const TallyScreen({super.key, this.initialLedger});

  @override
  State<TallyScreen> createState() => _TallyScreenState();
}

class _TallyScreenState extends State<TallyScreen> with SingleTickerProviderStateMixin {
  late TabController tabs;
  List<dynamic> ledgers = [];
  List<dynamic> history = [];
  int? selectedLedgerId;
  DateTime fromDate = DateTime.now().subtract(const Duration(days: 30));
  DateTime toDate = DateTime.now();
  bool filterByDate = true;

  File? selectedFile;
  String? selectedFileName;
  final manualTextCtrl = TextEditingController();
  final extractedEditCtrl = TextEditingController();

  bool scanning = false;
  String scanStepText = '';
  Map<String, dynamic>? activeReport;

  @override
  void initState() {
    super.initState();
    tabs = TabController(length: 5, vsync: this);
    selectedLedgerId = toIntOrNull(widget.initialLedger?['id']);
    _initLoad();
  }

  @override
  void dispose() {
    tabs.dispose();
    manualTextCtrl.dispose();
    extractedEditCtrl.dispose();
    super.dispose();
  }

  Future<void> _initLoad() async {
    final app = context.read<AppState>();
    final cid = app.api.companyId;
    if (cid == null) return;

    final lAll = await app.local.getEntities(cid, 'ledger');
    final filtered = lAll.where((l) => !toBool(l['is_group'])).toList()
      ..sort((a, b) => (a['name'] ?? '').toString().compareTo((b['name'] ?? '').toString()));
    final cachedHist = await app.local.getEntities(cid, 'tally_report');
    cachedHist.sort((a, b) => toInt(b['id']).compareTo(toInt(a['id'])));

    if (mounted) {
      setState(() {
        ledgers = filtered;
        if (selectedLedgerId == null && filtered.isNotEmpty) {
          final nonSys = filtered.where((l) => !toBool(l['is_system'])).toList();
          selectedLedgerId = toIntOrNull((nonSys.isNotEmpty ? nonSys.first : filtered.first)['id']);
        }
        history = cachedHist;
        if (cachedHist.isNotEmpty && cachedHist.first['result'] is Map) {
          activeReport = Map<String, dynamic>.from(cachedHist.first);
          extractedEditCtrl.text = (activeReport?['extracted_text'] ?? '').toString();
        }
      });
    }

    try {
      final res = await app.api.get('/tally');
      final list = List<dynamic>.from(res['reports'] ?? []);
      if (mounted) {
        setState(() {
          if (list.isNotEmpty) history = list;
        });
      }
    } catch (_) {}
  }

  Future<void> _pickPdf() async {
    final res = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['pdf', 'csv', 'txt'],
    );
    if (res != null && res.files.single.path != null) {
      setState(() {
        selectedFile = File(res.files.single.path!);
        selectedFileName = res.files.single.name;
      });
    }
  }

  Future<void> _pickImage(ImageSource source) async {
    final x = await ImagePicker().pickImage(source: source, imageQuality: 90);
    if (x != null) {
      setState(() {
        selectedFile = File(x.path);
        selectedFileName = x.name;
      });
    }
  }

  Future<void> _runTallyScan() async {
    if (selectedLedgerId == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Please select a Client Ledger first.')));
      return;
    }
    if (selectedFile == null && manualTextCtrl.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Upload a PDF/Image of client ledger or paste ledger text.')),
      );
      return;
    }

    setState(() {
      scanning = true;
      scanStepText = 'Uploading & auto-scanning PDF/Image text in background...';
    });

    final app = context.read<AppState>();
    try {
      final fields = <String, String>{
        'ledger_id': selectedLedgerId.toString(),
        if (filterByDate) 'from_date': fromDate.toIso8601String().split('T').first,
        if (filterByDate) 'to_date': toDate.toIso8601String().split('T').first,
        if (manualTextCtrl.text.trim().isNotEmpty) 'manual_text': manualTextCtrl.text.trim(),
      };
      final res = await app.api.uploadMultipart('/tally/analyze', fields, file: selectedFile);
      final report = Map<String, dynamic>.from(res['report'] ?? {});
      final rid = toInt(report['id']);
      if (rid > 0 && app.api.companyId != null) {
        await app.local.upsertEntity(app.api.companyId!, 'tally_report', rid, report);
      }
      if (mounted) {
        setState(() {
          activeReport = report;
          extractedEditCtrl.text = (report['extracted_text'] ?? '').toString();
          history = [report, ...history.where((h) => toInt(h['id']) != rid)];
        });
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('AI Ledger Tally complete!')));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Tally failed: $e')));
      }
    } finally {
      if (mounted) {
        setState(() {
          scanning = false;
          scanStepText = '';
        });
      }
    }
  }

  Future<void> _openSavedReport(int id) async {
    final app = context.read<AppState>();
    setState(() => scanning = true);
    try {
      final res = await app.api.get('/tally/$id');
      final report = Map<String, dynamic>.from(res['report'] ?? {});
      if (app.api.companyId != null) {
        await app.local.upsertEntity(app.api.companyId!, 'tally_report', id, report);
      }
      if (mounted) {
        setState(() {
          activeReport = report;
          extractedEditCtrl.text = (report['extracted_text'] ?? '').toString();
        });
      }
    } catch (e) {
      if (app.api.companyId != null) {
        final localAll = await app.local.getEntities(app.api.companyId!, 'tally_report');
        final hit = localAll.where((r) => toInt(r['id']) == id).toList();
        if (hit.isNotEmpty && mounted) {
          setState(() {
            activeReport = hit.first;
            extractedEditCtrl.text = (hit.first['extracted_text'] ?? '').toString();
          });
          return;
        }
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Could not open report: $e')));
      }
    } finally {
      if (mounted) setState(() => scanning = false);
    }
  }

  Future<void> _retallyFromEditedText() async {
    final rid = toIntOrNull(activeReport?['id']);
    if (rid == null || rid <= 0) return;
    setState(() {
      scanning = true;
      scanStepText = 'Re-parsing text & running AI reconciliation...';
    });
    final app = context.read<AppState>();
    try {
      final res = await app.api.put('/tally/$rid/retally', {
        'raw_text': extractedEditCtrl.text,
        if (filterByDate) 'from_date': fromDate.toIso8601String().split('T').first,
        if (filterByDate) 'to_date': toDate.toIso8601String().split('T').first,
      });
      final report = Map<String, dynamic>.from(res['report'] ?? {});
      if (app.api.companyId != null) {
        await app.local.upsertEntity(app.api.companyId!, 'tally_report', rid, report);
      }
      if (mounted) {
        setState(() {
          activeReport = report;
        });
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Re-tallied successfully!')));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Re-tally failed: $e')));
      }
    } finally {
      if (mounted) {
        setState(() {
          scanning = false;
          scanStepText = '';
        });
      }
    }
  }

  Future<void> _exportDiffPdf() async {
    if (activeReport == null) return;
    final app = context.read<AppState>();
    final result = Map<String, dynamic>.from(activeReport!['result'] ?? {});
    final sum = Map<String, dynamic>.from(result['summary'] ?? activeReport!['summary'] ?? {});
    final diffs = List<dynamic>.from(result['differences'] ?? []);
    final missC = List<dynamic>.from(result['missing_in_client'] ?? []);
    final missO = List<dynamic>.from(result['missing_in_ours'] ?? []);

    final doc = pw.Document();
    doc.addPage(
      pw.MultiPage(
        build: (_) => [
          pw.Text(
            '${app.activeCompany?['name'] ?? 'Eazy Accounts'} - AI LEDGER TALLY',
            style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold),
          ),
          pw.Text('Client: ${activeReport!['ledger_name']} | Range: ${activeReport!['from_date'] ?? 'All'} to ${activeReport!['to_date'] ?? 'All'}'),
          pw.SizedBox(height: 6),
          pw.Text(
            'Matched: ${sum['matched_count'] ?? 0} | Differences: ${sum['difference_count'] ?? 0} | '
            'Missing Client: ${sum['missing_in_client_count'] ?? 0} | Missing Ours: ${sum['missing_in_ours_count'] ?? 0}',
          ),
          pw.Text(
            'Cash Diff: ${app.formatAmount(toDouble(sum['cash_difference']))} | Weight Diff: ${toDouble(sum['weight_difference']).toStringAsFixed(3)} gm',
          ),
          pw.Divider(),
          if (diffs.isNotEmpty) ...[
            pw.Text('DIFFERENCES (${diffs.length})', style: pw.TextStyle(fontWeight: pw.FontWeight.bold)),
            for (final d in diffs)
              pw.Text(
                '• Ours [${d['our']?['date']}] ${d['our']?['weight']}g / ${app.formatAmount(d['our']?['cash'])} '
                'vs Client [${d['client']?['date']}] ${d['client']?['weight']}g / ${app.formatAmount(d['client']?['cash'])} '
                '=> ${(d['reasons'] as List? ?? []).join(', ')}',
                style: const pw.TextStyle(fontSize: 9),
              ),
            pw.SizedBox(height: 6),
          ],
          if (missC.isNotEmpty) ...[
            pw.Text('MISSING IN CLIENT STATEMENT (${missC.length})', style: pw.TextStyle(fontWeight: pw.FontWeight.bold)),
            for (final m in missC)
              pw.Text(
                '• ${m['date']} | ${m['type']} #${m['voucher_no'] ?? ''} | Wt: ${m['weight']} | Rate: ${m['rate']} | Cash: ${app.formatAmount(m['cash'])}',
                style: const pw.TextStyle(fontSize: 9),
              ),
            pw.SizedBox(height: 6),
          ],
          if (missO.isNotEmpty) ...[
            pw.Text('MISSING IN OUR LEDGER (${missO.length})', style: pw.TextStyle(fontWeight: pw.FontWeight.bold)),
            for (final m in missO)
              pw.Text(
                '• ${m['date']} | Wt: ${m['weight']} | Rate: ${m['rate']} | Cash: ${app.formatAmount(m['cash'])} | ${m['narration'] ?? ''}',
                style: const pw.TextStyle(fontSize: 9),
              ),
          ],
        ],
      ),
    );
    await Printing.layoutPdf(onLayout: (_) async => doc.save());
  }

  void _showHistorySheet() {
    showModalBottomSheet(
      context: context,
      builder: (_) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const ListTile(
              title: Text('PAST TALLY REPORTS', style: TextStyle(fontWeight: FontWeight.bold, color: AppTheme.primaryDark)),
            ),
            if (history.isEmpty)
              const Padding(padding: EdgeInsets.all(16), child: Text('No saved tally reports yet.'))
            else
              Flexible(
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: history.length,
                  itemBuilder: (_, i) {
                    final h = Map<String, dynamic>.from(history[i]);
                    final s = Map<String, dynamic>.from(h['summary'] ?? {});
                    return ListTile(
                      leading: Icon(
                        toBool(s['is_fully_tallied']) ? Icons.verified : Icons.warning_amber,
                        color: toBool(s['is_fully_tallied']) ? AppTheme.creditGreen : AppTheme.debitRed,
                      ),
                      title: Text('${h['ledger_name'] ?? 'Client'} (${h['source_file_name'] ?? ''})'),
                      subtitle: Text('Diffs: ${s['difference_count'] ?? 0} | Miss: ${(toInt(s['missing_in_client_count']) + toInt(s['missing_in_ours_count']))}'),
                      onTap: () {
                        Navigator.pop(context);
                        _openSavedReport(toInt(h['id']));
                      },
                    );
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final result = Map<String, dynamic>.from(activeReport?['result'] ?? {});
    final sum = Map<String, dynamic>.from(result['summary'] ?? activeReport?['summary'] ?? {});
    final diffs = List<dynamic>.from(result['differences'] ?? []);
    final missClient = List<dynamic>.from(result['missing_in_client'] ?? []);
    final missOurs = List<dynamic>.from(result['missing_in_ours'] ?? []);
    final matched = List<dynamic>.from(result['matched'] ?? []);

    return Scaffold(
      appBar: LegacyAppBar(
        title: 'AI Ledger Tally',
        subtitle: (app.activeCompany?['name'] ?? '').toString(),
        actions: [
          IconButton(icon: const Icon(Icons.history), tooltip: 'Past Tallies', onPressed: _showHistorySheet),
          if (activeReport != null)
            IconButton(icon: const Icon(Icons.picture_as_pdf), tooltip: 'Export Diff PDF', onPressed: _exportDiffPdf),
        ],
      ),
      body: Column(
        children: [
          // Setup Card: Client + Date Range + PDF/Image Upload
          Card(
            margin: const EdgeInsets.all(8),
            color: AppTheme.whiteSmoke,
            child: Padding(
              padding: const EdgeInsets.all(10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  DropdownButtonFormField<int>(
                    value: ledgers.any((l) => toIntOrNull(l['id']) == selectedLedgerId) ? selectedLedgerId : null,
                    decoration: const InputDecoration(labelText: 'Select Client / Ledger *', isDense: true),
                    items: ledgers
                        .map((l) => DropdownMenuItem<int>(value: toInt(l['id']), child: Text((l['name'] ?? '').toString())))
                        .toList(),
                    onChanged: (v) => setState(() => selectedLedgerId = v),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Checkbox(
                        value: filterByDate,
                        activeColor: AppTheme.primaryDark,
                        onChanged: (v) => setState(() => filterByDate = v ?? true),
                      ),
                      Expanded(
                        child: OutlinedButton.icon(
                          icon: const Icon(Icons.date_range, size: 16),
                          label: Text(
                            filterByDate
                                ? '${app.formatDate(fromDate)}  →  ${app.formatDate(toDate)}'
                                : 'All Dates (Tap to filter)',
                            style: const TextStyle(fontSize: 12),
                          ),
                          onPressed: () async {
                            final r = await showDateRangePicker(
                              context: context,
                              firstDate: DateTime(2000),
                              lastDate: DateTime(2100),
                              initialDateRange: DateTimeRange(start: fromDate, end: toDate),
                            );
                            if (r != null) {
                              setState(() {
                                fromDate = r.start;
                                toDate = r.end;
                                filterByDate = true;
                              });
                            }
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      ElevatedButton.icon(
                        icon: const Icon(Icons.picture_as_pdf, size: 16),
                        label: const Text('PDF / CSV', style: TextStyle(fontSize: 12)),
                        onPressed: scanning ? null : _pickPdf,
                      ),
                      ElevatedButton.icon(
                        icon: const Icon(Icons.image, size: 16),
                        label: const Text('IMAGE', style: TextStyle(fontSize: 12)),
                        onPressed: scanning ? null : () => _pickImage(ImageSource.gallery),
                      ),
                      ElevatedButton.icon(
                        icon: const Icon(Icons.camera_alt, size: 16),
                        label: const Text('CAMERA', style: TextStyle(fontSize: 12)),
                        onPressed: scanning ? null : () => _pickImage(ImageSource.camera),
                      ),
                    ],
                  ),
                  if (selectedFileName != null) ...[
                    const SizedBox(height: 6),
                    Text('File: $selectedFileName', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: AppTheme.primaryDark)),
                  ],
                  const SizedBox(height: 6),
                  TextField(
                    controller: manualTextCtrl,
                    maxLines: 2,
                    decoration: const InputDecoration(
                      isDense: true,
                      labelText: 'Or Paste Client Ledger Text (Optional)',
                      hintText: '2026-12-20  12.500gm  @7200  90000 Cr',
                    ),
                  ),
                  const SizedBox(height: 8),
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(backgroundColor: AppTheme.fabAmber, foregroundColor: Colors.black),
                    icon: scanning
                        ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                        : const Icon(Icons.compare_arrows),
                    label: Text(
                      scanning ? scanStepText : 'SCAN & AI TALLY LEDGERS',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    onPressed: scanning ? null : _runTallyScan,
                  ),
                ],
              ),
            ),
          ),

          if (activeReport != null) ...[
            // Summary Strip
            Container(
              width: double.infinity,
              color: AppTheme.tableHeader,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              child: Text(
                'Cash Diff: ${app.formatAmount(toDouble(sum['cash_difference']))}  |  '
                'Wt Diff: ${toDouble(sum['weight_difference']).toStringAsFixed(3)}gm  |  '
                'Match: ${sum['matched_count'] ?? 0}  •  Diff: ${sum['difference_count'] ?? 0}',
                style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold),
              ),
            ),
            Container(
              color: AppTheme.primaryDark,
              child: TabBar(
                controller: tabs,
                isScrollable: true,
                indicatorColor: AppTheme.fabAmber,
                labelColor: Colors.white,
                tabs: [
                  Tab(text: 'DIFFS (${diffs.length})'),
                  Tab(text: 'MISS CLIENT (${missClient.length})'),
                  Tab(text: 'MISS OURS (${missOurs.length})'),
                  Tab(text: 'MATCHED (${matched.length})'),
                  const Tab(text: 'TEXT / EDIT'),
                ],
              ),
            ),
            Expanded(
              child: TabBarView(
                controller: tabs,
                children: [
                  // Tab 1: Differences
                  diffs.isEmpty
                      ? const Center(child: Text('No field differences found!'))
                      : ListView.separated(
                          itemCount: diffs.length,
                          separatorBuilder: (_, __) => const Divider(height: 1),
                          itemBuilder: (_, i) {
                            final d = Map<String, dynamic>.from(diffs[i]);
                            final our = Map<String, dynamic>.from(d['our'] ?? {});
                            final cli = Map<String, dynamic>.from(d['client'] ?? {});
                            final reasons = (d['reasons'] as List? ?? []).join(' • ');
                            return Card(
                              margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                              child: Padding(
                                padding: const EdgeInsets.all(10),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(reasons, style: const TextStyle(color: AppTheme.debitRed, fontWeight: FontWeight.bold, fontSize: 12)),
                                    const SizedBox(height: 4),
                                    Text(
                                      'OURS:   ${our['date']} | Wt: ${our['weight']} | Rate: ${our['rate']} | Cash: ${app.formatAmount(our['cash'])} (${our['side']})',
                                      style: const TextStyle(fontSize: 11),
                                    ),
                                    Text(
                                      'CLIENT: ${cli['date']} | Wt: ${cli['weight']} | Rate: ${cli['rate']} | Cash: ${app.formatAmount(cli['cash'])} (${cli['side']})',
                                      style: const TextStyle(fontSize: 11),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),

                  // Tab 2: Missing in Client Statement
                  missClient.isEmpty
                      ? const Center(child: Text('No entries missing on client statement.'))
                      : ListView.separated(
                          itemCount: missClient.length,
                          separatorBuilder: (_, __) => const Divider(height: 1),
                          itemBuilder: (_, i) {
                            final m = Map<String, dynamic>.from(missClient[i]);
                            return ListTile(
                              leading: const Icon(Icons.error_outline, color: AppTheme.debitRed),
                              title: Text('${m['date']} • ${m['type'] ?? ''} #${m['voucher_no'] ?? ''}'),
                              subtitle: Text('Wt: ${m['weight']} | Rate: ${m['rate']} | ${m['narration'] ?? ''}'),
                              trailing: Text(app.formatAmount(m['cash']), style: const TextStyle(fontWeight: FontWeight.bold, color: AppTheme.debitRed)),
                            );
                          },
                        ),

                  // Tab 3: Missing in Ours (with 1-tap Create Voucher!)
                  missOurs.isEmpty
                      ? const Center(child: Text('No extra client entries missing from your ledger.'))
                      : ListView.separated(
                          itemCount: missOurs.length,
                          separatorBuilder: (_, __) => const Divider(height: 1),
                          itemBuilder: (_, i) {
                            final m = Map<String, dynamic>.from(missOurs[i]);
                            final ledgerMap = ledgers.firstWhere(
                              (l) => toIntOrNull(l['id']) == selectedLedgerId,
                              orElse: () => null,
                            );
                            return ListTile(
                              leading: const Icon(Icons.add_alert, color: Colors.orange),
                              title: Text('${m['date']} • Cash: ${app.formatAmount(m['cash'])}'),
                              subtitle: Text('Wt: ${m['weight']} | Rate: ${m['rate']} | ${m['narration'] ?? ''}'),
                              trailing: TextButton(
                                onPressed: () {
                                  DateTime? dt;
                                  try {
                                    dt = DateTime.parse((m['date'] ?? '').toString());
                                  } catch (_) {}
                                  final wt = toDouble(m['weight']);
                                  final rt = toDouble(m['rate']);
                                  final extraInfo = [
                                    if (wt > 0) 'Wt: $wt',
                                    if (rt > 0) 'Rate: $rt',
                                    if ((m['narration'] ?? '').toString().isNotEmpty) m['narration'].toString(),
                                  ].join(' | ');
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (_) => AddEditVoucherScreen(
                                        initialType: (m['side'] == 'Debit') ? 'Receipt' : 'Sales',
                                        initialParty: ledgerMap is Map ? Map<String, dynamic>.from(ledgerMap) : null,
                                        initialAmount: toDouble(m['cash']),
                                        initialDate: dt,
                                        initialNarration: extraInfo.isEmpty ? null : extraInfo,
                                      ),
                                    ),
                                  );
                                },
                                child: const Text('+ VOUCHER'),
                              ),
                            );
                          },
                        ),

                  // Tab 4: Matched
                  matched.isEmpty
                      ? const Center(child: Text('No exact matched entries yet.'))
                      : ListView.separated(
                          itemCount: matched.length,
                          separatorBuilder: (_, __) => const Divider(height: 1),
                          itemBuilder: (_, i) {
                            final row = Map<String, dynamic>.from(matched[i]);
                            final our = Map<String, dynamic>.from(row['our'] ?? {});
                            return ListTile(
                              leading: const Icon(Icons.check_circle, color: AppTheme.creditGreen),
                              title: Text('${our['date']} • ${our['type'] ?? ''} #${our['voucher_no'] ?? ''}'),
                              subtitle: Text('Wt: ${our['weight']} | Rate: ${our['rate']}'),
                              trailing: Text(app.formatAmount(our['cash']), style: const TextStyle(fontWeight: FontWeight.bold, color: AppTheme.creditGreen)),
                            );
                          },
                        ),

                  // Tab 5: Scanned Text & Manual Correction
                  Padding(
                    padding: const EdgeInsets.all(10),
                    child: Column(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: extractedEditCtrl,
                            maxLines: null,
                            expands: true,
                            textAlignVertical: TextAlignVertical.top,
                            decoration: const InputDecoration(
                              labelText: 'Scanned PDF/Image Text (Edit any OCR digit & tap Re-Tally)',
                              border: OutlineInputBorder(),
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton.icon(
                            icon: const Icon(Icons.refresh),
                            label: const Text('RE-TALLY FROM EDITED TEXT'),
                            onPressed: scanning ? null : _retallyFromEditedText,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ] else
            const Expanded(
              child: Center(
                child: Padding(
                  padding: EdgeInsets.all(20),
                  child: Text(
                    'Select a client ledger & date range, then upload a PDF or Image of your client\'s statement to automatically scan text and tally Date, Weight, Rate, Cash & Entries.',
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
