import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/state/app_state.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/safe_cast.dart';
import '../auth/login_screen.dart';
import '../company_home/company_home_screen.dart';
import '../settings/backup_recovery_screen.dart';
import 'add_edit_company_screen.dart';

/// Exact 1:1 replica of DashboardEazyAccounts.java + dashboardeazyaccounts.xml + customizeddashboardtabs.xml
class CompanyDashboardScreen extends StatefulWidget {
  const CompanyDashboardScreen({super.key});

  @override
  State<CompanyDashboardScreen> createState() => _CompanyDashboardScreenState();
}

class _CompanyDashboardScreenState extends State<CompanyDashboardScreen> {
  List<dynamic> allCompanies = [];
  bool loading = true;
  bool searching = false;
  String? error;
  String search = '';
  final searchCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final app = context.read<AppState>();
    final cached = await app.local.getCompanies();
    if (cached.isNotEmpty && mounted) {
      setState(() {
        allCompanies = cached;
        loading = false;
      });
    }

    try {
      final res = await app.api.get('/companies');
      final list = List<dynamic>.from(res['companies'] ?? []);
      await app.local.saveCompanies(list);
      if (mounted) {
        setState(() {
          allCompanies = list;
          loading = false;
          error = null;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          loading = false;
          if (allCompanies.isEmpty) error = e.toString();
        });
      }
    }
  }

  Future<void> _openCompany(Map<String, dynamic> company) async {
    final app = context.read<AppState>();
    await app.selectCompany(company);
    if (!mounted) return;
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const CompanyHomeScreen()),
    );
    _load();
  }

  Future<void> _backupCompany(Map<String, dynamic> company) async {
    final app = context.read<AppState>();
    app.api.companyId = toInt(company['id']);
    try {
      final res = await app.api.post('/company/backup-drive', {});
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(res['message']?.toString() ?? 'Cloud & Drive backup complete!')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Backup error: $e')));
      }
    }
  }

  void _showCompanyContextDialog(Map<String, dynamic> company) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: Text((company['name'] ?? '').toString(), style: const TextStyle(fontWeight: FontWeight.bold)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.edit, color: AppTheme.primaryDark),
              title: const Text('Edit'),
              onTap: () async {
                Navigator.pop(context);
                final updated = await Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => AddEditCompanyScreen(company: company)),
                );
                if (updated == true) _load();
              },
            ),
            ListTile(
              leading: const Icon(Icons.cloud_upload, color: AppTheme.appthemePrimary),
              title: const Text('Sync / Backup Company'),
              onTap: () async {
                Navigator.pop(context);
                await _backupCompany(company);
              },
            ),
            ListTile(
              leading: const Icon(Icons.restore, color: AppTheme.primaryDark),
              title: const Text('Restore Cloud / Local Backup'),
              onTap: () async {
                Navigator.pop(context);
                final app = context.read<AppState>();
                await app.selectCompany(company);
                if (!mounted) return;
                Navigator.push(context, MaterialPageRoute(builder: (_) => const BackupRecoveryScreen()));
              },
            ),
            ListTile(
              leading: const Icon(Icons.delete, color: Colors.red),
              title: const Text('Delete', style: TextStyle(color: Colors.red)),
              onTap: () {
                Navigator.pop(context);
                _confirmDelete(company);
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _confirmDelete(Map<String, dynamic> company) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Delete Company?'),
        content: Text('Delete "${company['name']}"? Cloud backups remain safe in Google Drive & Neon.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('No')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Yes'),
          ),
        ],
      ),
    );
    if (yes == true && mounted) {
      final app = context.read<AppState>();
      app.api.companyId = toInt(company['id']);
      await app.api.delete('/company');
      _load();
    }
  }

  void _showAboutDialog() {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('About Easy Accounts'),
        content: const Text(
          'JND Eazy Accounts v6.5.7\n'
          'Full-Cloud Accounting & Inventory\n'
          'Live Sync: Every 10 seconds to Neon Cloud + Google Drive + Local SQLite Backup.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('OK')),
        ],
      ),
    );
  }

  void _showHelpDialog() {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Help'),
        content: const SingleChildScrollView(
          child: Text(
            '1. Tap + to create a Company.\n'
            '2. Long press any Company tile to Edit, Delete, Backup or Restore.\n'
            '3. Inside a Company, create Account Groups, Party Ledgers, Stock Groups & Items, Vouchers, or use AI Tally.\n'
            '4. Every entry is saved locally in milliseconds and synced automatically to Google Drive & Cloud every 10 seconds.',
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('OK')),
        ],
      ),
    );
  }

  void _showContactDialog() {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Contact Us'),
        content: const Text('JND Easy Accounts Cloud\nSupport: ask.gunjmehta@gmail.com'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('OK')),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final filtered = search.trim().isEmpty
        ? allCompanies
        : allCompanies
            .where((c) => (c['name'] ?? '').toString().toLowerCase().contains(search.trim().toLowerCase()))
            .toList();

    final utilityTiles = searching
        ? <({String label, String icon, IconData fallback, VoidCallback onTap})>[]
        : [
            (label: 'SETTINGS', icon: 'assets/icons/settings_icon_new.png', fallback: Icons.settings, onTap: () {
              if (allCompanies.isNotEmpty) {
                _openCompany(Map<String, dynamic>.from(allCompanies.first));
              } else {
                _showHelpDialog();
              }
            }),
            (label: 'ABOUT US', icon: 'assets/icons/aboutus_icon.png', fallback: Icons.info, onTap: _showAboutDialog),
            (label: 'HELP', icon: 'assets/icons/help_icon_new.png', fallback: Icons.help, onTap: _showHelpDialog),
            (label: 'CONTACT US', icon: 'assets/icons/phone.png', fallback: Icons.phone, onTap: _showContactDialog),
          ];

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
                  hintText: 'Search Company...',
                  hintStyle: TextStyle(color: Colors.white70),
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                ),
                onChanged: (v) => setState(() => search = v),
              ),
            )
          : LegacyAppBar(
              title: 'Eazy Accounts',
              subtitle: app.user?['email']?.toString(),
              actions: [
                IconButton(
                  icon: Image.asset('assets/icons/ic_search_black_24dp.png',
                      color: Colors.black, width: 22, height: 22, errorBuilder: (_, __, ___) => const Icon(Icons.search, color: Colors.black)),
                  tooltip: 'Search',
                  onPressed: () => setState(() => searching = true),
                ),
                IconButton(
                  icon: Image.asset('assets/icons/ic_action_refresh.png',
                      color: Colors.black, width: 22, height: 22, errorBuilder: (_, __, ___) => const Icon(Icons.refresh, color: Colors.black)),
                  tooltip: 'Refresh',
                  onPressed: _load,
                ),
                PopupMenuButton<String>(
                  icon: const Icon(Icons.more_vert, color: Colors.black),
                  onSelected: (v) async {
                    if (v == 'about') {
                      _showAboutDialog();
                    } else if (v == 'logout') {
                      await app.logout();
                      if (!mounted) return;
                      Navigator.of(context).pushReplacement(
                        MaterialPageRoute(builder: (_) => const LoginScreen()),
                      );
                    }
                  },
                  itemBuilder: (_) => const [
                    PopupMenuItem(value: 'about', child: Text('About Easy Accounts')),
                    PopupMenuItem(value: 'logout', child: Text('Logout')),
                  ],
                ),
              ],
            ),
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : error != null
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(error!, style: const TextStyle(color: Colors.red), textAlign: TextAlign.center),
                      const SizedBox(height: 8),
                      ElevatedButton(onPressed: _load, child: const Text('Retry')),
                    ],
                  ),
                )
              : GridView.builder(
                  padding: const EdgeInsets.all(10),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    mainAxisSpacing: 10,
                    crossAxisSpacing: 10,
                    childAspectRatio: 1.42,
                  ),
                  itemCount: filtered.length + utilityTiles.length,
                  itemBuilder: (_, idx) {
                    if (idx < filtered.length) {
                      final c = Map<String, dynamic>.from(filtered[idx]);
                      return LegacyDashboardTile(
                        title: (c['name'] ?? '').toString(),
                        iconAsset: 'assets/icons/new_company_icon.png',
                        fallbackIcon: Icons.business,
                        topLeftBadge: Image.asset(
                          'assets/icons/online.png',
                          width: 22,
                          height: 22,
                          errorBuilder: (_, __, ___) => const Icon(Icons.cloud_done, color: Colors.greenAccent, size: 20),
                        ),
                        onTap: () => _openCompany(c),
                        onLongPress: () => _showCompanyContextDialog(c),
                      );
                    }
                    final util = utilityTiles[idx - filtered.length];
                    return LegacyDashboardTile(
                      title: util.label,
                      iconAsset: util.icon,
                      fallbackIcon: util.fallback,
                      onTap: util.onTap,
                    );
                  },
                ),
      floatingActionButton: LegacyFab(
        tooltip: 'Create New Company',
        onPressed: () async {
          final created = await Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const AddEditCompanyScreen()),
          );
          if (created == true) _load();
        },
      ),
    );
  }
}
