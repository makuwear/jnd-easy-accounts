import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/state/app_state.dart';
import '../../core/theme/app_theme.dart';
import '../auth/login_screen.dart';
import '../company_home/company_home_screen.dart';
import 'add_edit_company_screen.dart';

class CompanyDashboardScreen extends StatefulWidget {
  const CompanyDashboardScreen({super.key});

  @override
  State<CompanyDashboardScreen> createState() => _CompanyDashboardScreenState();
}

class _CompanyDashboardScreenState extends State<CompanyDashboardScreen> {
  List<dynamic> allCompanies = [];
  bool loading = true;
  String? error;
  String search = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final app = context.read<AppState>();
    // 1. Instant local SQLite render (0ms lag)
    final cached = await app.local.getCompanies();
    if (cached.isNotEmpty && mounted) {
      setState(() {
        allCompanies = cached;
        loading = false;
      });
    }

    // 2. Refresh from cloud in background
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

  void _showCompanyMenu(Map<String, dynamic> company) {
    showModalBottomSheet(
      context: context,
      builder: (_) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.open_in_new, color: AppTheme.primaryDark),
              title: const Text('Open Company'),
              onTap: () {
                Navigator.pop(context);
                _openCompany(company);
              },
            ),
            ListTile(
              leading: const Icon(Icons.edit, color: AppTheme.primaryDark),
              title: const Text('Edit Company'),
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
              title: const Text('Backup Company Now'),
              onTap: () async {
                Navigator.pop(context);
                await _backupCompany(company);
              },
            ),
            ListTile(
              leading: const Icon(Icons.delete, color: Colors.red),
              title: const Text('Delete Company', style: TextStyle(color: Colors.red)),
              onTap: () {
                Navigator.pop(context);
                _deleteCompany(company);
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _openCompany(Map<String, dynamic> company) async {
    await context.read<AppState>().selectCompany(company);
    if (!mounted) return;
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const CompanyHomeScreen()),
    );
  }

  Future<void> _backupCompany(Map<String, dynamic> company) async {
    final app = context.read<AppState>();
    try {
      await app.selectCompany(company);
      await app.syncNow(forceSnapshot: true);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Backup saved to Cloud & Local Device!')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Backup failed: $e')));
    }
  }

  Future<void> _deleteCompany(Map<String, dynamic> company) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Warning'),
        content: Text('Are you sure to delete ${company['name']}?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('NO')),
          ElevatedButton(onPressed: () => Navigator.pop(context, true), child: const Text('YES')),
        ],
      ),
    );
    if (ok != true) return;
    final app = context.read<AppState>();
    try {
      await app.selectCompany(company);
      await app.api.delete('/company');
      if (!mounted) return;
      _load();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Delete failed: $e')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final filtered = search.trim().isEmpty
        ? allCompanies
        : allCompanies
            .where((c) => (c['name'] ?? '').toString().toLowerCase().contains(search.trim().toLowerCase()))
            .toList();

    return Scaffold(
      appBar: LegacyAppBar(
        title: 'Eazy Accounts',
        subtitle: app.user?['email']?.toString(),
        actions: [
          IconButton(icon: const Icon(Icons.refresh), onPressed: _load),
          PopupMenuButton<String>(
            color: AppTheme.dashboardMenuBg,
            onSelected: (v) async {
              if (v == 'pin') {
                _showSetPinDialog();
              } else if (v == 'logout') {
                await app.logout();
                if (!mounted) return;
                Navigator.pushAndRemoveUntil(
                  context,
                  MaterialPageRoute(builder: (_) => const LoginScreen()),
                  (_) => false,
                );
              }
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'pin', child: Text('Change App PIN', style: TextStyle(color: Colors.white))),
              PopupMenuItem(value: 'logout', child: Text('Logout', style: TextStyle(color: Colors.white))),
            ],
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(10),
            child: TextField(
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.search),
                hintText: 'Search Company...',
              ),
              onChanged: (val) => setState(() => search = val),
            ),
          ),
          Expanded(
            child: loading && filtered.isEmpty
                ? const Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        CircularProgressIndicator(),
                        SizedBox(height: 12),
                        Text('Loading companies from cloud...'),
                      ],
                    ),
                  )
                : error != null && filtered.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(error!, style: const TextStyle(color: Colors.red)),
                            const SizedBox(height: 8),
                            ElevatedButton(onPressed: _load, child: const Text('RETRY')),
                          ],
                        ),
                      )
                    : filtered.isEmpty
                        ? Center(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Text('No companies yet. Tap + to create one.'),
                                const SizedBox(height: 8),
                                ElevatedButton(
                                  onPressed: () async {
                                    final created = await Navigator.push(
                                      context,
                                      MaterialPageRoute(builder: (_) => const AddEditCompanyScreen()),
                                    );
                                    if (created == true) _load();
                                  },
                                  child: const Text('CREATE COMPANY'),
                                ),
                              ],
                            ),
                          )
                        : GridView.builder(
                            padding: const EdgeInsets.all(10),
                            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                              crossAxisCount: 2,
                              crossAxisSpacing: 10,
                              mainAxisSpacing: 10,
                              childAspectRatio: 1.25,
                            ),
                            itemCount: filtered.length,
                            itemBuilder: (_, i) {
                              final c = Map<String, dynamic>.from(filtered[i]);
                              return InkWell(
                                onTap: () => _openCompany(c),
                                onLongPress: () => _showCompanyMenu(c),
                                child: Container(
                                  padding: const EdgeInsets.fromLTRB(8, 8, 8, 10),
                                  color: AppTheme.dashboardMenuBg,
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                    children: [
                                      Row(
                                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                        children: [
                                          const Icon(Icons.cloud_done, color: Colors.white70, size: 18),
                                          Image.asset(
                                            'assets/icons/company_icon.png',
                                            width: 36,
                                            height: 36,
                                            errorBuilder: (_, __, ___) => const Icon(Icons.business, color: Colors.white, size: 34),
                                          ),
                                        ],
                                      ),
                                      Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            (c['name'] ?? '').toString().toUpperCase(),
                                            maxLines: 2,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontSize: 15,
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            '${c['currency_code'] ?? 'INR'} (${c['currency_symbol'] ?? '₹'})',
                                            style: const TextStyle(color: Colors.white70, fontSize: 11),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () async {
          final created = await Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const AddEditCompanyScreen()),
          );
          if (created == true) _load();
        },
        child: const Icon(Icons.add),
      ),
    );
  }

  void _showSetPinDialog() {
    final ctrl = TextEditingController();
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Set App PIN'),
        content: TextField(
          controller: ctrl,
          keyboardType: TextInputType.number,
          obscureText: true,
          decoration: const InputDecoration(labelText: 'New PIN (4-8 digits)'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('CANCEL')),
          ElevatedButton(
            onPressed: () async {
              final pin = ctrl.text.trim();
              if (pin.length < 4) {
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('PIN must be at least 4 digits.')));
                return;
              }
              try {
                await context.read<AppState>().api.post('/auth/set-pin', {'pin': pin});
                if (mounted) {
                  Navigator.pop(context);
                  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('App PIN updated.')));
                }
              } catch (e) {
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Failed to set PIN: $e')));
                }
              }
            },
            child: const Text('SAVE'),
          ),
        ],
      ),
    );
  }
}
