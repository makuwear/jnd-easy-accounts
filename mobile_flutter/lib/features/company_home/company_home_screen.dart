import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/state/app_state.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/safe_cast.dart';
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

/// Exact 1:1 replica of CompanyTabView.java + companytabview.xml + dialogue_dashboard_add.xml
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
    final grpCount = ledgers.where((l) => toBool(l['is_group']) && l['name'] != 'Default').length;
    final itemGrpCount = items.where((i) => toBool(i['is_group'])).length;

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

  /// Exact dialogue_dashboard_add.xml AlertDialog ("Add" -> Account Group | Stock)
  void _openQuickAddDialog() {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Add'),
        contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: Image.asset('assets/icons/add_accountgroup.png',
                  width: 30, height: 30, errorBuilder: (_, __, ___) => const Icon(Icons.group_add, color: AppTheme.primaryDark)),
              title: const Text('Account Group'),
              onTap: () async {
                Navigator.pop(context);
                await Navigator.push(context, MaterialPageRoute(builder: (_) => const AddEditLedgerScreen(isGroup: true)));
                _computeLocalStats();
              },
            ),
            const Divider(height: 1),
            ListTile(
              leading: Image.asset('assets/icons/add_stock.png',
                  width: 30, height: 30, errorBuilder: (_, __, ___) => const Icon(Icons.inventory, color: AppTheme.primaryDark)),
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

    final tiles = <_HomeTile>[
      _HomeTile(
        'ACCOUNT GROUP',
        'assets/icons/new_account_grp_icon1.png',
        Icons.account_balance_wallet,
        count: '${stats['account_groups_count'] ?? 0}',
        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AccountGroupsScreen())).then((_) => _computeLocalStats()),
      ),
      _HomeTile(
        'ALL VOUCHERS',
        'assets/icons/new_vouchers_icon1.png',
        Icons.receipt_long,
        count: '${stats['todays_vouchers_count'] ?? 0}',
        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AllVouchersScreen())).then((_) => _computeLocalStats()),
      ),
      _HomeTile(
        'STOCK',
        'assets/icons/new_stock_icon1.png',
        Icons.inventory_2,
        count: '${stats['item_groups_count'] ?? 0}',
        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const StockGroupsScreen())).then((_) => _computeLocalStats()),
      ),
      _HomeTile(
        'BOX DETAILS',
        'assets/icons/new_vouchers_icon1.png',
        Icons.all_inbox,
        count: '${stats['box_count'] ?? 0}',
        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const BoxesScreen())).then((_) => _computeLocalStats()),
      ),
      _HomeTile(
        'REPORT',
        'assets/icons/new_report_icon1.png',
        Icons.bar_chart,
        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ReportsMenuScreen())),
      ),
      _HomeTile(
        'CONFIGURATION',
        'assets/icons/settings_icon_new.png',
        Icons.settings,
        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ConfigurationMenuScreen())),
      ),
      _HomeTile(
        'ORDER',
        'assets/icons/shopping27.png',
        Icons.shopping_cart,
        count: '${stats['orders_count'] ?? 0}',
        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const OrdersTabScreen(initialTab: 0))).then((_) => _computeLocalStats()),
      ),
      _HomeTile(
        'VENDOR',
        'assets/icons/delivery33.png',
        Icons.local_shipping,
        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const OrdersTabScreen(initialTab: 1))).then((_) => _computeLocalStats()),
      ),
      _HomeTile(
        'BARCODED ITEMS',
        'assets/icons/qr_code_scan_icon.png',
        Icons.qr_code_scanner,
        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const BarcodedItemsBookScreen())),
      ),
      _HomeTile(
        'TALLY (PDF/IMG)',
        'assets/icons/bhavbook.png',
        Icons.compare_arrows,
        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const TallyScreen())),
      ),
      _HomeTile(
        'SYNC COMPANY',
        'assets/icons/new_account_grp_icon1.png',
        Icons.cloud_sync,
        onTap: () async {
          final yes = await showDialog<bool>(
            context: context,
            builder: (_) => AlertDialog(
              title: const Text('Sync Company'),
              content: const Text('Do you want to sync your companies data?'),
              actions: [
                TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('No')),
                ElevatedButton(onPressed: () => Navigator.pop(context, true), child: const Text('Yes')),
              ],
            ),
          );
          if (yes == true) {
            await app.syncNow(forceSnapshot: true);
            if (mounted) {
              ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Cloud sync: ${app.syncStatusText}')));
            }
          }
        },
      ),
      _HomeTile(
        'COMPANY USERS',
        'assets/icons/user2.png',
        Icons.group,
        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const CompanyUsersScreen())),
      ),
    ];

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: LegacyAppBar(
        title: (company['name'] ?? 'Company').toString(),
        subtitle: '${company['currency_code'] ?? 'INR'} • ${app.syncStatusText}',
        actions: [
          IconButton(
            icon: app.isSyncing
                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                : Image.asset('assets/icons/ic_action_refresh.png',
                    color: Colors.white, width: 22, height: 22, errorBuilder: (_, __, ___) => const Icon(Icons.sync)),
            tooltip: 'Sync Now',
            onPressed: () => app.syncNow(forceSnapshot: true),
          ),
          IconButton(
            icon: const Icon(Icons.cloud_done_outlined),
            tooltip: 'Backup & Restore',
            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const BackupRecoveryScreen())),
          ),
        ],
      ),
      body: GridView.builder(
        padding: const EdgeInsets.all(10),
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          mainAxisSpacing: 10,
          crossAxisSpacing: 10,
          childAspectRatio: 1.42,
        ),
        itemCount: tiles.length,
        itemBuilder: (_, i) {
          final t = tiles[i];
          return LegacyDashboardTile(
            title: t.title,
            iconAsset: t.iconAsset,
            fallbackIcon: t.fallbackIcon,
            countText: t.count,
            onTap: t.onTap,
          );
        },
      ),
      floatingActionButton: LegacyFab(
        tooltip: 'Add',
        onPressed: _openQuickAddDialog,
      ),
    );
  }
}

class _HomeTile {
  final String title;
  final String iconAsset;
  final IconData fallbackIcon;
  final String? count;
  final VoidCallback onTap;
  _HomeTile(this.title, this.iconAsset, this.fallbackIcon, {this.count, required this.onTap});
}
