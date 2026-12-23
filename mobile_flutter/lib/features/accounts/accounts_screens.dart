import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/state/app_state.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/safe_cast.dart';
import '../reports/reports_screens.dart';
import '../stock/stock_screens.dart';
import '../tally/tally_screen.dart';
import '../vouchers/vouchers_screens.dart';

/// Exact 1:1 replica of NewAccountGroupView.java + newaccountgroupview.xml + customizelistforaccountgroup.xml
class AccountGroupsScreen extends StatefulWidget {
  const AccountGroupsScreen({super.key});

  @override
  State<AccountGroupsScreen> createState() => _AccountGroupsScreenState();
}

class _AccountGroupsScreenState extends State<AccountGroupsScreen> {
  List<dynamic> allGroups = [];
  List<dynamic> allLedgers = [];
  bool searching = false;
  String search = '';
  final searchCtrl = TextEditingController();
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
    final grp = all.where((l) => toBool(l['is_group'])).toList()
      ..sort((a, b) => (a['name'] ?? '').toString().compareTo((b['name'] ?? '').toString()));
    final accs = all.where((l) => !toBool(l['is_group'])).toList();
    if (mounted) {
      setState(() {
        allGroups = grp;
        allLedgers = accs;
      });
    }
  }

  double _groupBalance(int groupId, int currencyIdx) {
    final key = 'current_balance_currency$currencyIdx';
    double sum = 0;
    for (final l in allLedgers) {
      if (toIntOrNull(l['under_id']) == groupId) {
        sum += toDouble(l[key]);
      }
    }
    return sum;
  }

  void _showGroupContext(Map<String, dynamic> g) {
    final isSys = toBool(g['is_system']);
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: Text((g['name'] ?? '').toString(), style: const TextStyle(fontWeight: FontWeight.bold)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.list, color: AppTheme.primaryDark),
              title: const Text('Open Accounts'),
              onTap: () {
                Navigator.pop(context);
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => LedgerListScreen(groupId: toInt(g['id']), groupName: g['name']?.toString())),
                ).then((_) => _loadLocal());
              },
            ),
            if (!isSys)
              ListTile(
                leading: const Icon(Icons.edit, color: AppTheme.primaryDark),
                title: const Text('Edit'),
                onTap: () async {
                  Navigator.pop(context);
                  await Navigator.push(context, MaterialPageRoute(builder: (_) => AddEditLedgerScreen(isGroup: true, ledger: g)));
                  _loadLocal();
                },
              ),
            if (!isSys)
              ListTile(
                leading: const Icon(Icons.delete, color: Colors.red),
                title: const Text('Delete', style: TextStyle(color: Colors.red)),
                onTap: () async {
                  Navigator.pop(context);
                  final count = allLedgers.where((l) => toIntOrNull(l['under_id']) == toInt(g['id'])).length;
                  if (count > 0) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Move or delete accounts inside this group first.')),
                    );
                    return;
                  }
                  await context.read<AppState>().deleteEntityLocalFirst(entity: 'ledger', id: toInt(g['id']));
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
    final sym = app.currencySymbol;
    final multiCur = app.isFeatureEnabled('AllowMultiCurrency');
    final groups = search.trim().isEmpty
        ? allGroups
        : allGroups.where((g) => (g['name'] ?? '').toString().toLowerCase().contains(search.trim().toLowerCase())).toList();

    return Scaffold(
      backgroundColor: const Color(0xFFF3F3F3),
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
                  hintText: 'Search Account Group...',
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
              subtitle: 'Account Groups',
              actions: [
                IconButton(
                  icon: Image.asset('assets/icons/ic_search_black_24dp.png',
                      color: Colors.black, width: 22, height: 22, errorBuilder: (_, __, ___) => const Icon(Icons.search, color: Colors.black)),
                  onPressed: () => setState(() => searching = true),
                ),
                IconButton(
                  icon: const Icon(Icons.list_alt, color: Colors.black),
                  tooltip: 'All Accounts',
                  onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const LedgerListScreen())),
                ),
                IconButton(
                  icon: const Icon(Icons.close, color: Colors.black),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
      body: groups.isEmpty
          ? const Center(child: Text('No Account Groups. Tap + to create one.'))
          : ListView.builder(
              padding: const EdgeInsets.all(4),
              itemCount: groups.length,
              itemBuilder: (_, i) {
                final g = Map<String, dynamic>.from(groups[i]);
                final gid = toInt(g['id']);
                final bal1 = _groupBalance(gid, 1);
                final bal2 = multiCur ? _groupBalance(gid, 2) : 0.0;
                final bal3 = multiCur ? _groupBalance(gid, 3) : 0.0;

                return Card(
                  elevation: 2,
                  margin: const EdgeInsets.symmetric(horizontal: 4, vertical: 3),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
                  child: InkWell(
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => LedgerListScreen(groupId: gid, groupName: g['name']?.toString())),
                    ).then((_) => _loadLocal()),
                    onLongPress: () => _showGroupContext(g),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            (g['name'] ?? '').toString(),
                            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.black),
                          ),
                          const SizedBox(height: 4),
                          Wrap(
                            crossAxisAlignment: WrapCrossAlignment.center,
                            spacing: 6,
                            children: [
                              const Text('Balance : ', style: TextStyle(fontSize: 12, color: Colors.black)),
                              Text(
                                LegacyBalance.formatSigned(bal1, sym),
                                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: LegacyBalance.colorFor(bal1)),
                              ),
                              if (bal2.abs() > 0.0001)
                                Text(
                                  LegacyBalance.formatSigned(bal2, 'C2'),
                                  style: TextStyle(fontSize: 12, color: LegacyBalance.colorFor(bal2)),
                                ),
                              if (bal3.abs() > 0.0001)
                                Text(
                                  LegacyBalance.formatSigned(bal3, 'C3'),
                                  style: TextStyle(fontSize: 12, color: LegacyBalance.colorFor(bal3)),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
      floatingActionButton: LegacyFab(
        tooltip: 'Add Account Group',
        onPressed: () async {
          await Navigator.push(context, MaterialPageRoute(builder: (_) => const AddEditLedgerScreen(isGroup: true)));
          _loadLocal();
        },
      ),
    );
  }
}

/// Exact 1:1 replica of AccountListView.java + accountlistview.xml + customizelistforaccount.xml
class LedgerListScreen extends StatefulWidget {
  final int? groupId;
  final String? groupName;
  const LedgerListScreen({super.key, this.groupId, this.groupName});

  @override
  State<LedgerListScreen> createState() => _LedgerListScreenState();
}

class _LedgerListScreenState extends State<LedgerListScreen> {
  List<dynamic> allLedgers = [];
  bool searching = false;
  String search = '';
  final searchCtrl = TextEditingController();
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
    final isSys = toBool(ledger['is_system']);
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: Text((ledger['name'] ?? '').toString(), style: const TextStyle(fontWeight: FontWeight.bold)),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.account_balance_wallet, color: AppTheme.primaryDark),
                title: const Text('Open Account (Details / Vouchers / Price List)'),
                onTap: () {
                  Navigator.pop(context);
                  Navigator.push(context, MaterialPageRoute(builder: (_) => AccountVoucherTabScreen(ledger: ledger))).then((_) => _loadLocal());
                },
              ),
              if (!isSys)
                ListTile(
                  leading: const Icon(Icons.edit, color: AppTheme.primaryDark),
                  title: const Text('Edit'),
                  onTap: () async {
                    Navigator.pop(context);
                    await Navigator.push(context, MaterialPageRoute(builder: (_) => AddEditLedgerScreen(isGroup: false, ledger: ledger)));
                    _loadLocal();
                  },
                ),
              ListTile(
                leading: const Icon(Icons.compare_arrows, color: AppTheme.primaryDark),
                title: const Text('AI Tally (PDF / Img)'),
                onTap: () {
                  Navigator.pop(context);
                  Navigator.push(context, MaterialPageRoute(builder: (_) => TallyScreen(initialLedger: ledger)));
                },
              ),
              if (!isSys)
                ListTile(
                  leading: const Icon(Icons.delete, color: Colors.red),
                  title: const Text('Delete', style: TextStyle(color: Colors.red)),
                  onTap: () async {
                    Navigator.pop(context);
                    await context.read<AppState>().deleteEntityLocalFirst(entity: 'ledger', id: toInt(ledger['id']));
                    _loadLocal();
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final sym = app.currencySymbol;
    final list = search.trim().isEmpty
        ? allLedgers
        : allLedgers.where((l) => (l['name'] ?? '').toString().toLowerCase().contains(search.trim().toLowerCase())).toList();
    final isDefaultSysGroup = (widget.groupName ?? '').toLowerCase() == 'default';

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
                  hintText: 'Search Account...',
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
              subtitle: widget.groupName != null ? '${widget.groupName} - Accounts' : 'All Accounts',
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
      body: list.isEmpty
          ? const Center(child: Text('No Accounts found. Tap + to create Account.'))
          : ListView.separated(
              itemCount: list.length,
              separatorBuilder: (_, __) => const Divider(height: 1, color: Color(0xFFDADADA)),
              itemBuilder: (_, i) {
                final l = Map<String, dynamic>.from(list[i]);
                final bal1 = toDouble(l['current_balance_currency1']);
                final bal2 = toDouble(l['current_balance_currency2']);
                final bal3 = toDouble(l['current_balance_currency3']);

                return InkWell(
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => AccountVoucherTabScreen(ledger: l)),
                  ).then((_) => _loadLocal()),
                  onLongPress: () => _openContext(l),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          (l['name'] ?? '').toString(),
                          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.black),
                        ),
                        const SizedBox(height: 3),
                        Wrap(
                          crossAxisAlignment: WrapCrossAlignment.center,
                          spacing: 6,
                          children: [
                            const Text('Balance : ', style: TextStyle(fontSize: 12, color: Colors.black)),
                            Text(
                              LegacyBalance.formatSigned(bal1, sym),
                              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: LegacyBalance.colorFor(bal1)),
                            ),
                            if (bal2.abs() > 0.0001)
                              Text(
                                LegacyBalance.formatSigned(bal2, 'C2'),
                                style: TextStyle(fontSize: 12, color: LegacyBalance.colorFor(bal2)),
                              ),
                            if (bal3.abs() > 0.0001)
                              Text(
                                LegacyBalance.formatSigned(bal3, 'C3'),
                                style: TextStyle(fontSize: 12, color: LegacyBalance.colorFor(bal3)),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
      floatingActionButton: isDefaultSysGroup
          ? null
          : LegacyFab(
              tooltip: 'Add Account',
              onPressed: () async {
                await Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => AddEditLedgerScreen(isGroup: false, initialGroupId: widget.groupId)),
                );
                _loadLocal();
              },
            ),
    );
  }
}

/// Exact 1:1 replica of VoucherTabView.java + vouchertabview.xml + customtablayout.xml
/// Tabs at bottom (#0987a6 / #FFFFFF selected): Detail | Vouchers | Price List
class AccountVoucherTabScreen extends StatefulWidget {
  final Map<String, dynamic> ledger;
  const AccountVoucherTabScreen({super.key, required this.ledger});

  @override
  State<AccountVoucherTabScreen> createState() => _AccountVoucherTabScreenState();
}

class _AccountVoucherTabScreenState extends State<AccountVoucherTabScreen> {
  int _tabIndex = 0; // 0=Detail, 1=Vouchers, 2=Price List
  late Map<String, dynamic> ledger;
  List<dynamic> partyVouchers = [];
  List<dynamic> priceList = [];
  List<dynamic> allItems = [];
  String dateFilter = 'all';
  String typeFilter = 'ALL';
  String freezeFilter = 'all';
  bool fabOpen = false;
  int _rev = -1;

  @override
  void initState() {
    super.initState();
    ledger = Map<String, dynamic>.from(widget.ledger);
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
    final lid = toInt(ledger['id']);
    final ledgers = await app.local.getEntities(cid, 'ledger');
    final fresh = ledgers.where((e) => toIntOrNull(e['id']) == lid).firstOrNull ?? ledger;
    final vouchers = await app.local.getEntities(cid, 'voucher');
    final prices = await app.local.getEntities(cid, 'price_list');
    final items = await app.local.getEntities(cid, 'item');

    final mine = vouchers.where((v) => toIntOrNull(v['party_ledger_id']) == lid).toList()
      ..sort((a, b) => (b['voucher_date'] ?? '').toString().compareTo((a['voucher_date'] ?? '').toString()));

    if (mounted) {
      setState(() {
        ledger = Map<String, dynamic>.from(fresh);
        partyVouchers = mine;
        priceList = prices.where((p) => toIntOrNull(p['ledger_id']) == lid).toList();
        allItems = items.where((i) => !toBool(i['is_group'])).toList();
      });
    }
  }

  Future<void> _openNewVoucher(String vType) async {
    setState(() => fabOpen = false);
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => AddEditVoucherScreen(initialType: vType, initialParty: ledger)),
    );
    _loadLocal();
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final company = app.activeCompany ?? {};
    final showPriceList = app.isFeatureEnabled('PartyWicePriceList', fallback: true);
    final showBhav = app.isFeatureEnabled('ShowBhavInVoucher');

    final filteredVouchers = partyVouchers.where((v) {
      if (typeFilter != 'ALL' && v['type'] != typeFilter) return false;
      if (freezeFilter == 'freezed' && !toBool(v['is_freeze'])) return false;
      if (freezeFilter == 'unfreezed' && toBool(v['is_freeze'])) return false;
      if (dateFilter == 'today') {
        final today = DateTime.now().toIso8601String().split('T').first;
        if (!(v['voucher_date'] ?? '').toString().startsWith(today)) return false;
      } else if (dateFilter == '30d') {
        final cutoff = DateTime.now().subtract(const Duration(days: 30));
        try {
          if (DateTime.parse(v['voucher_date'].toString()).isBefore(cutoff)) return false;
        } catch (_) {}
      } else if (dateFilter == '6m') {
        final cutoff = DateTime.now().subtract(const Duration(days: 180));
        try {
          if (DateTime.parse(v['voucher_date'].toString()).isBefore(cutoff)) return false;
        } catch (_) {}
      } else if (dateFilter == '1y') {
        final cutoff = DateTime.now().subtract(const Duration(days: 365));
        try {
          if (DateTime.parse(v['voucher_date'].toString()).isBefore(cutoff)) return false;
        } catch (_) {}
      }
      return true;
    }).toList();

    return Scaffold(
      backgroundColor: AppTheme.formBackground,
      appBar: LegacyAppBar(
        title: (company['name'] ?? '').toString(),
        subtitle: (ledger['name'] ?? '').toString(),
        actions: [
          if ((ledger['primary_mobile_no'] ?? '').toString().trim().isNotEmpty)
            IconButton(
              icon: Image.asset('assets/icons/call.png', color: Colors.white, width: 22, height: 22, errorBuilder: (_, __, ___) => const Icon(Icons.call)),
              onPressed: () {
                final phone = ledger['primary_mobile_no'].toString().trim();
                launchUrl(Uri.parse('tel:$phone'));
              },
            ),
          IconButton(
            icon: const Icon(Icons.compare_arrows),
            tooltip: 'Tally Ledger (PDF/Img)',
            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => TallyScreen(initialLedger: ledger))),
          ),
          IconButton(
            icon: const Icon(Icons.picture_as_pdf),
            tooltip: 'Statement',
            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => LedgerStatementScreen(ledger: ledger))),
          ),
        ],
      ),
      drawer: _tabIndex == 1
          ? VoucherFilterDrawer(
              companyName: (company['name'] ?? '').toString(),
              dateFilter: dateFilter,
              typeFilter: typeFilter,
              freezeFilter: freezeFilter,
              showBhav: showBhav,
              onDateChanged: (v) => setState(() => dateFilter = v),
              onTypeChanged: (v) => setState(() => typeFilter = v),
              onFreezeChanged: (v) => setState(() => freezeFilter = v),
            )
          : null,
      body: Stack(
        children: [
          IndexedStack(
            index: _tabIndex,
            children: [
              _buildDetailsTab(app),
              _buildVouchersTab(app, filteredVouchers),
              _buildPriceListTab(app),
            ],
          ),
          if (_tabIndex == 1 && fabOpen)
            Positioned.fill(
              child: GestureDetector(
                onTap: () => setState(() => fabOpen = false),
                child: Container(color: Colors.black54),
              ),
            ),
          if (_tabIndex == 1)
            Positioned(
              right: 12,
              bottom: 12,
              child: VoucherSpeedDialFab(
                isOpen: fabOpen,
                showBhav: showBhav,
                onToggle: () => setState(() => fabOpen = !fabOpen),
                onSelectType: _openNewVoucher,
              ),
            ),
        ],
      ),
      bottomNavigationBar: Container(
        color: AppTheme.tabWidgetTeal,
        height: 58,
        child: Row(
          children: [
            _buildBottomTab(0, 'Details', 'assets/icons/details_blue.png', 'assets/icons/details_icon_white.png', Icons.info_outline),
            _buildBottomTab(1, 'Vouchers', 'assets/icons/vouchers_blue.png', 'assets/icons/vouchers_icon_white.png', Icons.receipt),
            if (showPriceList)
              _buildBottomTab(2, 'Price List', 'assets/icons/pricelist_blue.png', 'assets/icons/price_list_icon_white.png', Icons.price_change),
          ],
        ),
      ),
    );
  }

  Widget _buildBottomTab(int idx, String label, String selectedAsset, String unselectedAsset, IconData fallback) {
    final selected = _tabIndex == idx;
    return Expanded(
      child: InkWell(
        onTap: () => setState(() {
          _tabIndex = idx;
          fabOpen = false;
        }),
        child: Container(
          color: selected ? Colors.white : AppTheme.primaryDark,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Image.asset(
                selected ? selectedAsset : unselectedAsset,
                width: 24,
                height: 24,
                errorBuilder: (_, __, ___) => Icon(fallback, color: selected ? AppTheme.primaryDark : Colors.white, size: 22),
              ),
              const SizedBox(height: 2),
              Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: selected ? AppTheme.primaryDark : Colors.white,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDetailsTab(AppState app) {
    final curBal = toDouble(ledger['current_balance_currency1']);
    final openBal = toDouble(ledger['opening_balance_currency1']);
    return ListView(
      padding: const EdgeInsets.all(6),
      children: [
        LegacyFormCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text((ledger['name'] ?? '').toString(), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
              const Divider(),
              _detailRow('Opening Balance', LegacyBalance.formatSigned(openBal, app.currencySymbol), color: LegacyBalance.colorFor(openBal)),
              _detailRow('Current Balance', LegacyBalance.formatSigned(curBal, app.currencySymbol), color: LegacyBalance.colorFor(curBal)),
            ],
          ),
        ),
        LegacyFormCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _detailRow('Mobile No', (ledger['primary_mobile_no'] ?? '-').toString()),
              _detailRow('Address', (ledger['address'] ?? '-').toString()),
              _detailRow('Locality', (ledger['locality'] ?? '-').toString()),
              _detailRow('City', (ledger['city'] ?? '-').toString()),
              _detailRow('State', (ledger['state'] ?? '-').toString()),
              _detailRow('GSTIN No', (ledger['gstin_no'] ?? '-').toString()),
            ],
          ),
        ),
        LegacyFormCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _detailRow('Credit Period', (ledger['credit_period'] ?? '0').toString()),
              _detailRow('Credit Limit 1', (ledger['credit_limit_level1'] ?? '0').toString()),
              _detailRow('Credit Limit 2', (ledger['credit_limit_level2'] ?? '0').toString()),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(6),
          child: Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  icon: const Icon(Icons.edit, size: 17),
                  label: const Text('EDIT ACCOUNT', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12)),
                  onPressed: () async {
                    await Navigator.push(context, MaterialPageRoute(builder: (_) => AddEditLedgerScreen(isGroup: false, ledger: ledger)));
                    _loadLocal();
                  },
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(backgroundColor: AppTheme.appthemePrimary),
                  icon: const Icon(Icons.description, size: 17),
                  label: const Text('STATEMENT', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12)),
                  onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => LedgerStatementScreen(ledger: ledger))),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _detailRow(String label, String value, {Color color = Colors.black}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(width: 130, child: Text('$label:', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13))),
          Expanded(child: Text(value.isEmpty ? '-' : value, style: TextStyle(fontSize: 13, color: color, fontWeight: FontWeight.w600))),
        ],
      ),
    );
  }

  Widget _buildVouchersTab(AppState app, List<dynamic> list) {
    return Column(
      children: [
        Container(
          color: AppTheme.whiteSmoke,
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  'Filter: ${dateFilter.toUpperCase()} • $typeFilter (${list.length})',
                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppTheme.primaryDark),
                ),
              ),
              Builder(
                builder: (ctx) => TextButton.icon(
                  icon: const Icon(Icons.filter_list, size: 18),
                  label: const Text('Filters'),
                  onPressed: () => Scaffold.of(ctx).openDrawer(),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: list.isEmpty
              ? const Center(child: Text('No vouchers for this filter. Tap + to create.'))
              : ListView.separated(
                  padding: const EdgeInsets.only(bottom: 84),
                  itemCount: list.length,
                  separatorBuilder: (_, __) => const Divider(height: 1),
                  itemBuilder: (_, i) {
                    final v = Map<String, dynamic>.from(list[i]);
                    return VoucherLegacyRowTile(
                      voucher: v,
                      app: app,
                      showPartyName: false,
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
    );
  }

  Widget _buildPriceListTab(AppState app) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: priceList.isEmpty
          ? const Center(child: Text('No custom price list items for this account.'))
          : ListView.separated(
              itemCount: priceList.length,
              separatorBuilder: (_, __) => const Divider(height: 1),
              itemBuilder: (_, i) {
                final p = Map<String, dynamic>.from(priceList[i]);
                final item = allItems.where(
                  (e) => toIntOrNull(e['id']) == toIntOrNull(p['item_id']),
                ).firstOrNull ?? {'name': 'Item #${p['item_id']}'};
                return ListTile(
                  title: Text((item['name'] ?? '').toString(), style: const TextStyle(fontWeight: FontWeight.bold)),
                  subtitle: Text('Extra Charge: ${app.formatAmount(p['extra_charge_rate1'])}'),
                  trailing: Text(app.formatAmount(p['price_currency1']), style: const TextStyle(fontWeight: FontWeight.bold, color: AppTheme.primaryDark)),
                );
              },
            ),
      floatingActionButton: LegacyFab(
        tooltip: 'Add Party Price',
        onPressed: () async {
          await Navigator.push(context, MaterialPageRoute(builder: (_) => PartyPriceListScreen(ledger: ledger)));
          _loadLocal();
        },
      ),
    );
  }
}

/// Exact 1:1 replica of AddEditGroupView.java (activity_add_edit_group_view.xml) AND
/// AddAccountView.java (addaccountview.xml) with #DCDCDC background & white bordered custobackground cards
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
  final gstinCtrl = TextEditingController();
  final creditPeriodCtrl = TextEditingController();
  final creditLimit1Ctrl = TextEditingController();
  final creditLimit2Ctrl = TextEditingController();
  final openBal1Ctrl = TextEditingController();
  final openBal2Ctrl = TextEditingController();
  final openBal3Ctrl = TextEditingController();

  String selectedState = '-Select State-';
  String accountType = 'Credit';
  int? underId;
  List<dynamic> groups = [];
  bool saving = false;

  @override
  void initState() {
    super.initState();
    _initFromLedger(widget.ledger);
    _loadGroups();
  }

  void _initFromLedger(Map<String, dynamic>? l) {
    if (l != null) {
      nameCtrl.text = (l['name'] ?? '').toString();
      mobileCtrl.text = (l['primary_mobile_no'] ?? '').toString();
      addressCtrl.text = (l['address'] ?? '').toString();
      localityCtrl.text = (l['locality'] ?? '').toString();
      cityCtrl.text = (l['city'] ?? '').toString();
      final st = (l['state'] ?? '').toString();
      selectedState = AppTheme.indianStates.contains(st) ? st : '-Select State-';
      gstinCtrl.text = (l['gstin_no'] ?? '').toString();
      creditPeriodCtrl.text = (l['credit_period'] ?? '').toString();
      final cl1 = toDouble(l['credit_limit_level1']);
      final cl2 = toDouble(l['credit_limit_level2']);
      creditLimit1Ctrl.text = cl1 == 0 ? '' : cl1.toString();
      creditLimit2Ctrl.text = cl2 == 0 ? '' : cl2.toString();
      final ob1 = toDouble(l['opening_balance_currency1']);
      final ob2 = toDouble(l['opening_balance_currency2']);
      final ob3 = toDouble(l['opening_balance_currency3']);
      openBal1Ctrl.text = ob1 == 0 ? '' : ob1.abs().toString();
      openBal2Ctrl.text = ob2 == 0 ? '' : ob2.abs().toString();
      openBal3Ctrl.text = ob3 == 0 ? '' : ob3.abs().toString();
      accountType = ob1 < 0 ? 'Debit' : ((l['account_type'] ?? 'Credit').toString().isEmpty ? 'Credit' : l['account_type'].toString());
      underId = toIntOrNull(l['under_id']);
    } else {
      underId = widget.initialGroupId;
    }
  }

  Future<void> _loadGroups() async {
    final app = context.read<AppState>();
    final cid = app.api.companyId;
    if (cid == null) return;
    final all = await app.local.getEntities(cid, 'ledger');
    final list = all.where((l) => toBool(l['is_group'])).toList()
      ..sort((a, b) => (a['name'] ?? '').toString().compareTo((b['name'] ?? '').toString()));
    if (mounted) {
      setState(() {
        groups = list;
        if (!widget.isGroup && underId == null && groups.isNotEmpty) {
          underId = toIntOrNull(groups.first['id']);
        }
      });
    }
  }

  String _selectedGroupName() {
    if (underId == null || underId == 0) return 'Default';
    final found = groups.where((g) => toIntOrNull(g['id']) == underId).firstOrNull;
    return found != null ? (found['name'] ?? 'Default').toString() : 'Default';
  }

  /// Exact legacy AddAccountView btnAccountGroup picker AlertDialog
  void _pickAccountGroup() {
    if (groups.isEmpty) return;
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Select Account Group'),
        content: SizedBox(
          width: double.maxFinite,
          child: ListView.builder(
            shrinkWrap: true,
            itemCount: groups.length,
            itemBuilder: (_, i) {
              final g = groups[i];
              final gid = toIntOrNull(g['id']);
              return RadioListTile<int>(
                value: gid ?? 0,
                groupValue: underId,
                title: Text((g['name'] ?? '').toString()),
                onChanged: (v) {
                  setState(() => underId = v);
                  Navigator.pop(context);
                },
              );
            },
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
        ],
      ),
    );
  }

  Future<void> _save({bool saveAndNew = false}) async {
    if (nameCtrl.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(widget.isGroup ? 'Please enter Group Name.' : 'Please enter Account Name.')),
      );
      return;
    }
    setState(() => saving = true);
    final app = context.read<AppState>();
    final open1Raw = double.tryParse(openBal1Ctrl.text.trim()) ?? 0;
    final open2Raw = double.tryParse(openBal2Ctrl.text.trim()) ?? 0;
    final open3Raw = double.tryParse(openBal3Ctrl.text.trim()) ?? 0;
    final signedOpen1 = accountType == 'Debit' ? -open1Raw.abs() : open1Raw.abs();
    final signedOpen2 = accountType == 'Debit' ? -open2Raw.abs() : open2Raw.abs();
    final signedOpen3 = accountType == 'Debit' ? -open3Raw.abs() : open3Raw.abs();

    final body = {
      'name': nameCtrl.text.trim(),
      'is_group': widget.isGroup,
      'is_ledger': !widget.isGroup,
      'under_id': widget.isGroup ? 0 : (underId ?? 0),
      'primary_mobile_no': mobileCtrl.text.trim(),
      'address': addressCtrl.text.trim(),
      'locality': localityCtrl.text.trim(),
      'city': cityCtrl.text.trim(),
      'state': selectedState == '-Select State-' ? '' : selectedState,
      'gstin_no': gstinCtrl.text.trim(),
      'credit_period': creditPeriodCtrl.text.trim(),
      'credit_limit_level1': double.tryParse(creditLimit1Ctrl.text.trim()) ?? 0,
      'credit_limit_level2': double.tryParse(creditLimit2Ctrl.text.trim()) ?? 0,
      'opening_balance_currency1': open1Raw,
      'opening_balance_currency2': signedOpen2,
      'opening_balance_currency3': signedOpen3,
      'account_type': accountType,
    };

    final localRecord = Map<String, dynamic>.from(body)
      ..['opening_balance_currency1'] = signedOpen1
      ..['current_balance_currency1'] = widget.ledger?['current_balance_currency1'] ?? signedOpen1
      ..['current_balance_currency2'] = widget.ledger?['current_balance_currency2'] ?? signedOpen2
      ..['current_balance_currency3'] = widget.ledger?['current_balance_currency3'] ?? signedOpen3
      ..['is_system'] = widget.ledger?['is_system'] ?? false;

    await app.saveEntityLocalFirst(
      entity: 'ledger',
      existingId: widget.ledger?['id'],
      record: localRecord,
      pushPayload: body,
    );

    if (!mounted) return;
    if (saveAndNew && widget.ledger == null) {
      setState(() {
        saving = false;
        nameCtrl.clear();
        mobileCtrl.clear();
        addressCtrl.clear();
        localityCtrl.clear();
        cityCtrl.clear();
        gstinCtrl.clear();
        creditPeriodCtrl.clear();
        creditLimit1Ctrl.clear();
        creditLimit2Ctrl.clear();
        openBal1Ctrl.clear();
        openBal2Ctrl.clear();
        openBal3Ctrl.clear();
        selectedState = '-Select State-';
      });
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Saved! Enter next entry.')));
    } else {
      Navigator.pop(context, true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final enableGst = app.isFeatureEnabled('EnableGST', fallback: true);
    final showMultiCur = app.isFeatureEnabled('AllowMultiCurrency');
    final showCredit = app.isFeatureEnabled('ShowCreditLimit', fallback: true);
    final companyName = (app.activeCompany?['name'] ?? '').toString();

    return Scaffold(
      backgroundColor: AppTheme.formBackground,
      appBar: LegacyAppBar(
        title: companyName.isNotEmpty ? companyName : (widget.isGroup ? 'Account Group' : 'Account'),
        subtitle: widget.ledger == null
            ? (widget.isGroup ? 'Add Account Group' : 'Add Account')
            : (widget.isGroup ? 'Edit Account Group' : 'Edit Account'),
        actions: [
          IconButton(
            tooltip: 'Save',
            icon: Image.asset('assets/icons/save_button_white.png',
                color: Colors.black, width: 22, height: 22, errorBuilder: (_, __, ___) => const Icon(Icons.save, color: Colors.black)),
            onPressed: saving ? null : () => _save(),
          ),
          if (widget.ledger == null)
            IconButton(
              tooltip: 'Save & New',
              icon: const Icon(Icons.library_add, color: Colors.black),
              onPressed: saving ? null : () => _save(saveAndNew: true),
            ),
          IconButton(
            tooltip: 'Cancel',
            icon: Image.asset('assets/icons/close_button_white.png',
                color: Colors.black, width: 22, height: 22, errorBuilder: (_, __, ___) => const Icon(Icons.close, color: Colors.black)),
            onPressed: () => Navigator.pop(context),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
        children: [
          if (widget.isGroup) ...[
            // Exact activity_add_edit_group_view.xml
            LegacyFormCard(
              padding: const EdgeInsets.all(12),
              child: TextField(
                controller: nameCtrl,
                autofocus: true,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(labelText: 'Group Name*'),
              ),
            ),
          ] else ...[
            // Card 1: Account Name* + Account Group: [GroupName] [Account Group] button
            LegacyFormCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextField(
                    controller: nameCtrl,
                    textCapitalization: TextCapitalization.words,
                    decoration: const InputDecoration(labelText: 'Account Name*'),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      const Text('Group:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          _selectedGroupName(),
                          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppTheme.primaryDark),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 6),
                      ElevatedButton(
                        style: ElevatedButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8)),
                        onPressed: _pickAccountGroup,
                        child: const Text('Account Group', style: TextStyle(fontSize: 12)),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            // Card 2: CurrAmountLayoutPresenter (Opening Balance + Dr/Cr)
            LegacyFormCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Opening Balance', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: openBal1Ctrl,
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          decoration: InputDecoration(labelText: 'Amount (${app.currencySymbol})'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      ToggleButtons(
                        isSelected: [accountType == 'Debit', accountType == 'Credit'],
                        onPressed: (idx) => setState(() => accountType = idx == 0 ? 'Debit' : 'Credit'),
                        selectedColor: Colors.white,
                        fillColor: AppTheme.primaryDark,
                        constraints: const BoxConstraints(minHeight: 36, minWidth: 52),
                        children: const [
                          Text('Dr', style: TextStyle(fontWeight: FontWeight.bold)),
                          Text('Cr', style: TextStyle(fontWeight: FontWeight.bold)),
                        ],
                      ),
                    ],
                  ),
                  if (showMultiCur) ...[
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: openBal2Ctrl,
                            keyboardType: const TextInputType.numberWithOptions(decimal: true),
                            decoration: InputDecoration(labelText: app.companyConfig['SC2'] ?? 'Currency 2'),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: TextField(
                            controller: openBal3Ctrl,
                            keyboardType: const TextInputType.numberWithOptions(decimal: true),
                            decoration: InputDecoration(labelText: app.companyConfig['SC3'] ?? 'Currency 3'),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),

            // Card 3: Address, Locality, City, State Spinner, Phone no, GSTIN No
            LegacyFormCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextField(controller: addressCtrl, decoration: const InputDecoration(labelText: 'Address')),
                  const SizedBox(height: 8),
                  TextField(controller: localityCtrl, decoration: const InputDecoration(labelText: 'Locality')),
                  const SizedBox(height: 8),
                  TextField(controller: cityCtrl, decoration: const InputDecoration(labelText: 'City')),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      const Text('State:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                      const SizedBox(width: 12),
                      Expanded(
                        child: DropdownButton<String>(
                          isExpanded: true,
                          value: selectedState,
                          items: AppTheme.indianStates
                              .map((s) => DropdownMenuItem<String>(value: s, child: Text(s, style: const TextStyle(fontSize: 13))))
                              .toList(),
                          onChanged: (v) => setState(() => selectedState = v ?? '-Select State-'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  TextField(controller: mobileCtrl, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'Phone no')),
                  if (enableGst) ...[
                    const SizedBox(height: 8),
                    TextField(
                      controller: gstinCtrl,
                      textCapitalization: TextCapitalization.characters,
                      decoration: const InputDecoration(labelText: 'GSTIN No'),
                    ),
                  ],
                ],
              ),
            ),

            // Card 4: Credit Period, Credit Limit Level 1, Credit Limit Level 2
            if (showCredit)
              LegacyFormCard(
                child: Column(
                  children: [
                    TextField(controller: creditPeriodCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Credit Period')),
                    const SizedBox(height: 8),
                    TextField(
                      controller: creditLimit1Ctrl,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      decoration: const InputDecoration(labelText: 'Credit Limit Level 1'),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: creditLimit2Ctrl,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      decoration: const InputDecoration(labelText: 'Credit Limit Level 2'),
                    ),
                  ],
                ),
              ),
          ],
        ],
      ),
    );
  }
}
