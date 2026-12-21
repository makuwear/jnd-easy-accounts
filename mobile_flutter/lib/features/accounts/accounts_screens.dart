import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/state/app_state.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/safe_cast.dart';
import '../reports/reports_screens.dart';
import '../stock/stock_screens.dart';
import '../tally/tally_screen.dart';
import '../vouchers/vouchers_screens.dart';

class AccountGroupsScreen extends StatefulWidget {
  const AccountGroupsScreen({super.key});

  @override
  State<AccountGroupsScreen> createState() => _AccountGroupsScreenState();
}

class _AccountGroupsScreenState extends State<AccountGroupsScreen> {
  List<dynamic> allGroups = [];
  String search = '';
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
    final all = await app.local.getEntities(cid, 'ledger');
    final list = all.where((l) => toBool(l['is_group'])).toList()
      ..sort((a, b) => (a['name'] ?? '').toString().compareTo((b['name'] ?? '').toString()));
    if (mounted) setState(() => allGroups = list);
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final groups = search.trim().isEmpty
        ? allGroups
        : allGroups.where((g) => (g['name'] ?? '').toString().toLowerCase().contains(search.trim().toLowerCase())).toList();

    return Scaffold(
      appBar: LegacyAppBar(
        title: (app.activeCompany?['name'] ?? '').toString(),
        subtitle: 'Account Groups',
        actions: [
          IconButton(
            icon: const Icon(Icons.list_alt),
            tooltip: 'All Accounts',
            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const LedgerListScreen())),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(8),
            child: TextField(
              decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'Search Account Group...'),
              onChanged: (v) => setState(() => search = v),
            ),
          ),
          Expanded(
            child: ListView.separated(
              itemCount: groups.length,
              separatorBuilder: (_, __) => const Divider(height: 1),
              itemBuilder: (_, i) {
                final g = Map<String, dynamic>.from(groups[i]);
                return ListTile(
                  title: Text((g['name'] ?? '').toString(), style: const TextStyle(fontWeight: FontWeight.bold)),
                  subtitle: Text(g['is_system'] == true ? 'System Group' : 'Account Group'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => LedgerListScreen(groupId: g['id'], groupName: g['name']?.toString())),
                  ).then((_) => _loadLocal()),
                  onLongPress: g['is_system'] == true
                      ? null
                      : () async {
                          await Navigator.push(context, MaterialPageRoute(builder: (_) => AddEditLedgerScreen(isGroup: true, ledger: g)));
                          _loadLocal();
                        },
                );
              },
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () async {
          await Navigator.push(context, MaterialPageRoute(builder: (_) => const AddEditLedgerScreen(isGroup: true)));
          _loadLocal();
        },
        child: const Icon(Icons.add),
      ),
    );
  }
}

class LedgerListScreen extends StatefulWidget {
  final int? groupId;
  final String? groupName;
  const LedgerListScreen({super.key, this.groupId, this.groupName});

  @override
  State<LedgerListScreen> createState() => _LedgerListScreenState();
}

class _LedgerListScreenState extends State<LedgerListScreen> {
  List<dynamic> allLedgers = [];
  String search = '';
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
    final all = await app.local.getEntities(cid, 'ledger');
    final list = all.where((l) {
      if (toBool(l['is_group'])) return false;
      if (widget.groupId != null && toIntOrNull(l['under_id']) != widget.groupId) return false;
      return true;
    }).toList()
      ..sort((a, b) => (a['name'] ?? '').toString().compareTo((b['name'] ?? '').toString()));
    if (mounted) setState(() => allLedgers = list);
  }

  void _openContext(Map<String, dynamic> ledger) {
    showModalBottomSheet(
      context: context,
      builder: (_) => SafeArea(
        child: Wrap(
          children: [
            ListTile(
              leading: const Icon(Icons.receipt),
              title: const Text('Account Details / Statement'),
              onTap: () {
                Navigator.pop(context);
                Navigator.push(context, MaterialPageRoute(builder: (_) => LedgerStatementScreen(ledger: ledger)));
              },
            ),
            for (final vType in ['Sales', 'Purchase', 'Payment', 'Receipt'])
              ListTile(
                leading: const Icon(Icons.add_circle_outline, color: AppTheme.primaryDark),
                title: Text('$vType Voucher'),
                onTap: () {
                  Navigator.pop(context);
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => AddEditVoucherScreen(initialType: vType, initialParty: ledger)),
                  ).then((_) => _loadLocal());
                },
              ),
            ListTile(
              leading: const Icon(Icons.price_change, color: AppTheme.appthemePrimary),
              title: const Text('Party-wise Price List'),
              onTap: () {
                Navigator.pop(context);
                Navigator.push(context, MaterialPageRoute(builder: (_) => PartyPriceListScreen(ledger: ledger)));
              },
            ),
            ListTile(
              leading: const Icon(Icons.compare_arrows, color: AppTheme.primaryDark),
              title: const Text('Tally Ledger (Upload PDF / Img)'),
              onTap: () {
                Navigator.pop(context);
                Navigator.push(context, MaterialPageRoute(builder: (_) => TallyScreen(initialLedger: ledger)));
              },
            ),
            ListTile(
              leading: const Icon(Icons.edit),
              title: const Text('Edit Account'),
              onTap: () async {
                Navigator.pop(context);
                await Navigator.push(context, MaterialPageRoute(builder: (_) => AddEditLedgerScreen(isGroup: false, ledger: ledger)));
                _loadLocal();
              },
            ),
            if (ledger['is_system'] != true)
              ListTile(
                leading: const Icon(Icons.delete, color: Colors.red),
                title: const Text('Delete Account', style: TextStyle(color: Colors.red)),
                onTap: () async {
                  Navigator.pop(context);
                  await context.read<AppState>().deleteEntityLocalFirst(entity: 'ledger', id: ledger['id']);
                  _loadLocal();
                },
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final ledgers = search.trim().isEmpty
        ? allLedgers
        : allLedgers.where((l) => (l['name'] ?? '').toString().toLowerCase().contains(search.trim().toLowerCase())).toList();

    return Scaffold(
      appBar: LegacyAppBar(
        title: (app.activeCompany?['name'] ?? '').toString(),
        subtitle: widget.groupName ?? 'All Accounts / Ledgers',
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(8),
            child: TextField(
              decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'Search Ledger...'),
              onChanged: (v) => setState(() => search = v),
            ),
          ),
          Expanded(
            child: ListView.separated(
              itemCount: ledgers.length,
              separatorBuilder: (_, __) => const Divider(height: 1),
              itemBuilder: (_, i) {
                final l = Map<String, dynamic>.from(ledgers[i]);
                final bal = toDouble(l['current_balance_currency1']);
                return ListTile(
                  title: Text((l['name'] ?? '').toString(), style: const TextStyle(fontWeight: FontWeight.bold)),
                  subtitle: Text('${l['city'] ?? ''} ${l['primary_mobile_no'] ?? ''}'.trim()),
                  trailing: Text(
                    app.formatAmount(bal, withDrCr: true),
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: bal < 0 ? AppTheme.debitRed : AppTheme.creditGreen,
                    ),
                  ),
                  onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => LedgerStatementScreen(ledger: l))).then((_) => _loadLocal()),
                  onLongPress: () => _openContext(l),
                );
              },
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () async {
          await Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => AddEditLedgerScreen(isGroup: false, initialGroupId: widget.groupId)),
          );
          _loadLocal();
        },
        child: const Icon(Icons.add),
      ),
    );
  }
}

class AddEditLedgerScreen extends StatefulWidget {
  final bool isGroup;
  final Map<String, dynamic>? ledger;
  final int? initialGroupId;
  const AddEditLedgerScreen({super.key, required this.isGroup, this.ledger, this.initialGroupId});

  @override
  State<AddEditLedgerScreen> createState() => _AddEditLedgerScreenState();
}

class _AddEditLedgerScreenState extends State<AddEditLedgerScreen> {
  final nameCtrl = TextEditingController();
  final mobileCtrl = TextEditingController();
  final addressCtrl = TextEditingController();
  final localityCtrl = TextEditingController();
  final cityCtrl = TextEditingController();
  final stateCtrl = TextEditingController();
  final gstinCtrl = TextEditingController();
  final creditPeriodCtrl = TextEditingController();
  final creditLimit1Ctrl = TextEditingController(text: '0');
  final openBal1Ctrl = TextEditingController(text: '0');
  String accountType = 'Credit';
  int? underId;
  List<dynamic> groups = [];
  bool saving = false;

  @override
  void initState() {
    super.initState();
    final l = widget.ledger;
    if (l != null) {
      nameCtrl.text = (l['name'] ?? '').toString();
      mobileCtrl.text = (l['primary_mobile_no'] ?? '').toString();
      addressCtrl.text = (l['address'] ?? '').toString();
      localityCtrl.text = (l['locality'] ?? '').toString();
      cityCtrl.text = (l['city'] ?? '').toString();
      stateCtrl.text = (l['state'] ?? '').toString();
      gstinCtrl.text = (l['gstin_no'] ?? '').toString();
      creditPeriodCtrl.text = (l['credit_period'] ?? '').toString();
      creditLimit1Ctrl.text = (l['credit_limit_level1'] ?? 0).toString();
      final ob = toDouble(l['opening_balance_currency1']);
      openBal1Ctrl.text = ob.abs().toString();
      accountType = ob < 0 ? 'Debit' : ((l['account_type'] ?? 'Credit').toString().isEmpty ? 'Credit' : l['account_type'].toString());
      underId = toIntOrNull(l['under_id']);
    } else {
      underId = widget.initialGroupId;
    }
    _loadGroups();
  }

  Future<void> _loadGroups() async {
    final app = context.read<AppState>();
    final cid = app.api.companyId;
    if (cid == null) return;
    final all = await app.local.getEntities(cid, 'ledger');
    final list = all.where((l) => toBool(l['is_group'])).toList();
    if (mounted) {
      setState(() {
        groups = list;
        underId ??= groups.isNotEmpty ? toIntOrNull(groups.first['id']) : null;
      });
    }
  }

  Future<void> _save() async {
    if (nameCtrl.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(widget.isGroup ? 'Please enter Group Name.' : 'Please enter Account Name.')),
      );
      return;
    }
    setState(() => saving = true);
    final app = context.read<AppState>();
    final openRaw = double.tryParse(openBal1Ctrl.text) ?? 0;
    final signedOpen = accountType == 'Debit' ? -openRaw.abs() : openRaw.abs();
    final body = {
      'name': nameCtrl.text.trim(),
      'is_group': widget.isGroup,
      'under_id': underId ?? 0,
      'primary_mobile_no': mobileCtrl.text.trim(),
      'address': addressCtrl.text.trim(),
      'locality': localityCtrl.text.trim(),
      'city': cityCtrl.text.trim(),
      'state': stateCtrl.text.trim(),
      'gstin_no': gstinCtrl.text.trim(),
      'credit_period': creditPeriodCtrl.text.trim(),
      'credit_limit_level1': double.tryParse(creditLimit1Ctrl.text) ?? 0,
      'opening_balance_currency1': openRaw,
      'account_type': accountType,
    };
    final localRecord = Map<String, dynamic>.from(body)
      ..['opening_balance_currency1'] = signedOpen
      ..['current_balance_currency1'] = widget.ledger?['current_balance_currency1'] ?? signedOpen
      ..['is_system'] = widget.ledger?['is_system'] ?? false;

    await app.saveEntityLocalFirst(
      entity: 'ledger',
      existingId: widget.ledger?['id'],
      record: localRecord,
      pushPayload: body,
    );
    if (mounted) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: LegacyAppBar(
        title: widget.isGroup ? 'Account Group' : 'Ledger / Account',
        subtitle: widget.ledger == null ? 'Add' : 'Edit',
        actions: [IconButton(icon: const Icon(Icons.save), onPressed: saving ? null : _save)],
      ),
      body: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          TextField(controller: nameCtrl, decoration: InputDecoration(labelText: widget.isGroup ? 'Group Name *' : 'Account Name *')),
          const SizedBox(height: 10),
          if (groups.isNotEmpty)
            DropdownButtonFormField<int>(
              value: groups.any((g) => g['id'] == underId) ? underId : null,
              decoration: const InputDecoration(labelText: 'Under Group'),
              items: groups.map((g) => DropdownMenuItem<int>(value: g['id'], child: Text(g['name'].toString()))).toList(),
              onChanged: (v) => setState(() => underId = v),
            ),
          if (!widget.isGroup) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: TextField(controller: openBal1Ctrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Opening Balance')),
                ),
                const SizedBox(width: 8),
                SizedBox(
                  width: 120,
                  child: DropdownButtonFormField<String>(
                    value: accountType,
                    decoration: const InputDecoration(labelText: 'Dr/Cr'),
                    items: const [
                      DropdownMenuItem(value: 'Credit', child: Text('Credit')),
                      DropdownMenuItem(value: 'Debit', child: Text('Debit')),
                    ],
                    onChanged: (v) => setState(() => accountType = v ?? 'Credit'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            TextField(controller: mobileCtrl, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'Mobile No')),
            const SizedBox(height: 10),
            TextField(controller: addressCtrl, decoration: const InputDecoration(labelText: 'Address')),
            const SizedBox(height: 10),
            TextField(controller: localityCtrl, decoration: const InputDecoration(labelText: 'Locality')),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(child: TextField(controller: cityCtrl, decoration: const InputDecoration(labelText: 'City'))),
                const SizedBox(width: 8),
                Expanded(child: TextField(controller: stateCtrl, decoration: const InputDecoration(labelText: 'State'))),
              ],
            ),
            const SizedBox(height: 10),
            TextField(controller: gstinCtrl, decoration: const InputDecoration(labelText: 'GSTIN No')),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(child: TextField(controller: creditPeriodCtrl, decoration: const InputDecoration(labelText: 'Credit Period (days)'))),
                const SizedBox(width: 8),
                Expanded(child: TextField(controller: creditLimit1Ctrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Credit Limit'))),
              ],
            ),
          ],
          const SizedBox(height: 18),
          SizedBox(
            height: 44,
            child: ElevatedButton(onPressed: saving ? null : _save, child: const Text('SAVE')),
          ),
        ],
      ),
    );
  }
}
