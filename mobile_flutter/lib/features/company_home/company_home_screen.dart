import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/state/app_state.dart';
import '../../core/theme/app_theme.dart';
import '../accounts/accounts_screens.dart';
import '../barcode/barcoded_items_screen.dart';
import '../boxes/boxes_screen.dart';
import '../orders/orders_screen.dart';
import '../reports/reports_screens.dart';
import '../settings/backup_recovery_screen.dart';
import '../settings/settings_screens.dart';
import '../stock/stock_screens.dart';
import '../tally/tally_screen.dart';
import '../vouchers/vouchers_screens.dart';

class CompanyHomeScreen extends StatefulWidget {
  const CompanyHomeScreen({super.key});

  @override
  State<CompanyHomeScreen> createState() => _CompanyHomeScreenState();
}

class _CompanyHomeScreenState extends State<CompanyHomeScreen> {
  Map<String, int> stats = {};
  int _lastRevision = -1;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final rev = context.watch<AppState>().dataRevision;
    if (rev != _lastRevision) {
      _lastRevision = rev;
      _computeLocalStats();
    }
  }

  Future<void> _computeLocalStats() async {
    final app = context.read<AppState>();
    final cid = app.api.companyId;
    if (cid == null) return;
    final ledgers = await app.local.getEntities(cid, 'ledger');
    final vouchers = await app.local.getEntities(cid, 'voucher');
    final items = await app.local.getEntities(cid, 'item');
    final boxes = await app.local.getEntities(cid, 'box');
    final orders = await app.local.getEntities(cid, 'order');

    final todayStr = DateTime.now().toIso8601String().split('T').first;
    final todaysCount = vouchers.where((v) => (v['voucher_date'] ?? '').toString().startsWith(todayStr)).length;
    final grpCount = ledgers.where((l) => l['is_group'] == true && l['name'] != 'Default').length;
    final itemGrpCount = items.where((i) => i['is_group'] == true).length;

    if (mounted) {
      setState(() {
        stats = {
          'account_groups_count': grpCount,
          'todays_vouchers_count': todaysCount,
          'item_groups_count': itemGrpCount,
          'box_count': boxes.length,
          'orders_count': orders.length,
        };
      });
    }
  }

  void _openQuickAddDialog() {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Add'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: Image.asset('assets/icons/add_accountgroup.png', width: 28, height: 28,
                  errorBuilder: (_, __, ___) => const Icon(Icons.group_add, color: AppTheme.primaryDark)),
              title: const Text('Account Group'),
              onTap: () async {
                Navigator.pop(context);
                await Navigator.push(context, MaterialPageRoute(builder: (_) => const AddEditLedgerScreen(isGroup: true)));
                _computeLocalStats();
              },
            ),
            ListTile(
              leading: Image.asset('assets/icons/add_stock.png', width: 28, height: 28,
                  errorBuilder: (_, __, ___) => const Icon(Icons.inventory, color: AppTheme.primaryDark)),
              title: const Text('Stock'),
              onTap: () async {
                Navigator.pop(context);
                await Navigator.push(context, MaterialPageRoute(builder: (_) => const AddEditItemScreen(isGroup: true)));
                _computeLocalStats();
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
    final company = app.activeCompany ?? {};
    final tiles = <_DashTile>[
      _DashTile(
        title: 'ACCOUNT GROUP',
        count: (stats['account_groups_count'] ?? 0).toString(),
        iconAsset: 'assets/icons/new_account_grp_icon1.png',
        fallbackIcon: Icons.account_balance,
        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AccountGroupsScreen())).then((_) => _computeLocalStats()),
      ),
      _DashTile(
        title: 'VOUCHERS',
        count: (stats['todays_vouchers_count'] ?? 0).toString(),
        iconAsset: 'assets/icons/new_vouchers_icon1.png',
        fallbackIcon: Icons.receipt_long,
        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AllVouchersScreen())).then((_) => _computeLocalStats()),
      ),
      _DashTile(
        title: 'STOCK',
        count: (stats['item_groups_count'] ?? 0).toString(),
        iconAsset: 'assets/icons/new_stock_icon1.png',
        fallbackIcon: Icons.inventory_2,
        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const StockGroupsScreen())).then((_) => _computeLocalStats()),
      ),
      _DashTile(
        title: 'BOX DETAILS',
        count: (stats['box_count'] ?? 0).toString(),
        iconAsset: 'assets/icons/new_vouchers_icon1.png',
        fallbackIcon: Icons.all_inbox,
        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const BoxesScreen())).then((_) => _computeLocalStats()),
      ),
      _DashTile(
        title: 'REPORT',
        count: null,
        iconAsset: 'assets/icons/new_report_icon1.png',
        fallbackIcon: Icons.bar_chart,
        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ReportsMenuScreen())),
      ),
      _DashTile(
        title: 'TALLY',
        count: null,
        iconAsset: 'assets/icons/cashbook1.png',
        fallbackIcon: Icons.compare_arrows,
        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const TallyScreen())),
      ),
      _DashTile(
        title: 'CONFIGURATION',
        count: null,
        iconAsset: 'assets/icons/settings_icon_new.png',
        fallbackIcon: Icons.settings,
        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ConfigurationMenuScreen())),
      ),
      _DashTile(
        title: 'ORDER FORM',
        count: (stats['orders_count'] ?? 0).toString(),
        iconAsset: 'assets/icons/ic_bookmark.png',
        fallbackIcon: Icons.assignment,
        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const OrdersTabScreen(initialTab: 0))).then((_) => _computeLocalStats()),
      ),
      _DashTile(
        title: 'VENDOR',
        count: null,
        iconAsset: 'assets/icons/ic_vendor.png',
        fallbackIcon: Icons.storefront,
        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const OrdersTabScreen(initialTab: 1))).then((_) => _computeLocalStats()),
      ),
      _DashTile(
        title: 'BARCODED ITEMS',
        count: null,
        iconAsset: 'assets/icons/ic_action_scan.png',
        fallbackIcon: Icons.qr_code_scanner,
        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const BarcodedItemsBookScreen())),
      ),
      _DashTile(
        title: 'TODO & REMINDERS',
        count: null,
        iconAsset: 'assets/icons/new_account_grp_icon1.png',
        fallbackIcon: Icons.checklist,
        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const TodosScreen())),
      ),
      _DashTile(
        title: 'BACKUP & RECOVERY',
        count: null,
        iconAsset: 'assets/icons/new_account_grp_icon1.png',
        fallbackIcon: Icons.cloud_upload,
        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const BackupRecoveryScreen())),
      ),
      _DashTile(
        title: 'COMPANY USERS',
        count: null,
        iconAsset: 'assets/icons/new_account_grp_icon1.png',
        fallbackIcon: Icons.people,
        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const CompanyUsersScreen())),
      ),
    ];

    return Scaffold(
      appBar: LegacyAppBar(
        title: (company['name'] ?? 'Company').toString(),
        subtitle: '${company['currency_code'] ?? 'INR'} (${company['currency_symbol'] ?? '₹'}) • ${app.syncStatusText}',
        actions: [
          IconButton(
            icon: app.isSyncing
                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                : const Icon(Icons.sync),
            onPressed: () => app.syncNow(forceSnapshot: false),
          ),
          IconButton(icon: const Icon(Icons.close), onPressed: () => Navigator.pop(context)),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () => app.syncNow(forceSnapshot: false),
        child: GridView.builder(
          padding: const EdgeInsets.all(10),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            crossAxisSpacing: 10,
            mainAxisSpacing: 10,
            childAspectRatio: 1.18,
          ),
          itemCount: tiles.length,
          itemBuilder: (_, i) {
            final t = tiles[i];
            return InkWell(
              onTap: t.onTap,
              child: Container(
                padding: const EdgeInsets.fromLTRB(8, 6, 8, 10),
                color: AppTheme.dashboardMenuBg,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Text(
                          t.count ?? '',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 48,
                            fontWeight: FontWeight.normal,
                            height: 1.0,
                          ),
                        ),
                        Image.asset(
                          t.iconAsset,
                          width: 35,
                          height: 40,
                          color: Colors.white,
                          errorBuilder: (_, __, ___) => Icon(t.fallbackIcon, color: Colors.white, size: 34),
                        ),
                      ],
                    ),
                    Text(
                      t.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: _openQuickAddDialog,
        child: const Icon(Icons.add),
      ),
    );
  }
}

class _DashTile {
  final String title;
  final String? count;
  final String iconAsset;
  final IconData fallbackIcon;
  final VoidCallback onTap;
  _DashTile({required this.title, this.count, required this.iconAsset, required this.fallbackIcon, required this.onTap});
}
