import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/services/bluetooth_printer_service.dart';
import '../../core/state/app_state.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/safe_cast.dart';
import '../stock/stock_screens.dart';
import 'backup_recovery_screen.dart';
import 'currency_picker_screen.dart';
import 'payment_subscription_screen.dart';

class ConfigurationMenuScreen extends StatelessWidget {
  const ConfigurationMenuScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final items = [
      ('Cloud Sync, Backup & Restore', Icons.backup, () => Navigator.push(context, MaterialPageRoute(builder: (_) => const BackupRecoveryScreen()))),
      ('Features', Icons.toggle_on, () => Navigator.push(context, MaterialPageRoute(builder: (_) => const FeaturesScreen()))),
      ('Currency (All Countries)', Icons.currency_exchange, () async {
        final c = await Navigator.push<Map<String, dynamic>>(context, MaterialPageRoute(builder: (_) => const CurrencyPickerScreen()));
        if (c != null) {
          try {
            final res = await app.api.put('/company', {
              'currency_code': c['code'],
              'currency_name': c['name'],
              'currency_symbol': c['symbol'],
              'decimal_precision': toInt(c['decimal_precision'], 2),
            });
            if (res['company'] is Map) {
              await app.updateActiveCompanyLocal(Map<String, dynamic>.from(res['company']));
            }
            await app.syncNow();
            if (context.mounted) {
              ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Currency changed to ${c['code']} (${c['symbol']})')));
            }
          } catch (e) {
            if (context.mounted) {
              ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Currency update failed: $e')));
            }
          }
        }
      }),
      ('Date Format & Mode', Icons.calendar_today, () => Navigator.push(context, MaterialPageRoute(builder: (_) => const DateAndDisplayStringsScreen()))),
      ('Units & Precision', Icons.straighten, () => Navigator.push(context, MaterialPageRoute(builder: (_) => const UnitsListScreen()))),
      ('Bluetooth Receipt Printer', Icons.bluetooth_connected, () => BluetoothPrinterService.showPrinterDialog(context)),
      ('Company Users & Access', Icons.people, () => Navigator.push(context, MaterialPageRoute(builder: (_) => const CompanyUsersScreen()))),
      ('Subscription & Payments', Icons.payment, () => Navigator.push(context, MaterialPageRoute(builder: (_) => const PaymentSubscriptionScreen()))),
    ];

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: LegacyAppBar(title: (app.activeCompany?['name'] ?? '').toString(), subtitle: 'Configuration'),
      body: ListView.builder(
        padding: const EdgeInsets.all(6),
        itemCount: items.length,
        itemBuilder: (_, i) {
          final (title, icon, onTap) = items[i];
          return Card(
            elevation: 2,
            margin: const EdgeInsets.symmetric(horizontal: 4, vertical: 3),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
            child: ListTile(
              dense: true,
              leading: Icon(icon, color: AppTheme.primaryDark, size: 22),
              title: Text(title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: Colors.black)),
              onTap: onTap,
            ),
          );
        },
      ),
    );
  }
}

class FeaturesScreen extends StatefulWidget {
  const FeaturesScreen({super.key});

  @override
  State<FeaturesScreen> createState() => _FeaturesScreenState();
}

class _FeaturesScreenState extends State<FeaturesScreen> {
  static const featureKeys = [
    ('AllowMultiCurrency', 'Multi-Currency'),
    ('ShowBhavInVoucher', 'Show Bhav in Voucher'),
    ('ShowExtraChargeRate', 'Show Extra Charge Rate'),
    ('AllowFutureVoucher', 'Allow Future Voucher'),
    ('EnableGST', 'Enable GST / Tax'),
    ('PartyWicePriceList', 'Party-wise Price List'),
    ('EnableExcelImport', 'Enable Excel Import'),
    ('ShowAccountGroup', 'Show Account Group'),
    ('ShowItemizedSales', 'Itemized Sales'),
    ('ShowItemizedPurchase', 'Itemized Purchase'),
    ('ShowItemizedPayment', 'Itemized Payment'),
    ('ShowItemizedReceipt', 'Itemized Receipt'),
    ('AutoPostPoneToDo', 'Auto Postpone ToDo'),
  ];
  late Map<String, bool> values;
  bool saving = false;

  @override
  void initState() {
    super.initState();
    final app = context.read<AppState>();
    values = {for (final (k, _) in featureKeys) k: app.isFeatureEnabled(k)};
  }

  Future<void> _save() async {
    setState(() => saving = true);
    final app = context.read<AppState>();
    final payload = {for (final e in values.entries) e.key: e.value ? 'Yes' : 'No'};
    await app.saveConfigurationsLocalFirst(payload);
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: LegacyAppBar(
        title: 'Features',
        actions: [IconButton(icon: const Icon(Icons.save), onPressed: saving ? null : _save)],
      ),
      body: ListView(
        children: [
          for (final (k, label) in featureKeys)
            CheckboxListTile(
              title: Text(label),
              activeColor: AppTheme.primaryDark,
              value: values[k] ?? false,
              onChanged: (v) => setState(() => values[k] = v ?? false),
            ),
          Padding(
            padding: const EdgeInsets.all(14),
            child: ElevatedButton(onPressed: saving ? null : _save, child: const Text('SAVE FEATURES')),
          ),
        ],
      ),
    );
  }
}

class DateAndDisplayStringsScreen extends StatefulWidget {
  const DateAndDisplayStringsScreen({super.key});

  @override
  State<DateAndDisplayStringsScreen> createState() => _DateAndDisplayStringsScreenState();
}

class _DateAndDisplayStringsScreenState extends State<DateAndDisplayStringsScreen> {
  static const formats = [
    'yyyy-MM-dd', 'yyyy-MMM-dd', 'yy-MM-dd', 'dd-MM-yyyy', 'dd-MMM-yyyy', 'MM-dd-yyyy',
  ];
  late String dateFormat;
  late String mode;
  late String drCrPos;
  late TextEditingController drCtrl;
  late TextEditingController crCtrl;
  late TextEditingController multCtrl;

  @override
  void initState() {
    super.initState();
    final cfg = context.read<AppState>().companyConfig;
    dateFormat = formats.contains(cfg['DateFormat']) ? cfg['DateFormat']! : 'yyyy-MM-dd';
    mode = cfg['Mode'] == 'Trading' ? 'Trading' : 'Simple';
    drCrPos = cfg['Short_DrCr_Position'] == 'Suffix' ? 'Suffix' : 'Prefix';
    drCtrl = TextEditingController(text: cfg['Short_Debit'] ?? '+');
    crCtrl = TextEditingController(text: cfg['Short_Credit'] ?? '-');
    multCtrl = TextEditingController(text: cfg['MultiplierInPrint'] ?? '1');
  }

  Future<void> _save() async {
    final app = context.read<AppState>();
    final settings = {
      'DateFormat': dateFormat,
      'Mode': mode,
      'Short_Debit': drCtrl.text,
      'Short_Credit': crCtrl.text,
      'Short_DrCr_Position': drCrPos,
      'MultiplierInPrint': multCtrl.text,
    };
    await app.saveConfigurationsLocalFirst(settings);
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: LegacyAppBar(title: 'Date, Mode & Display Strings', actions: [IconButton(icon: const Icon(Icons.save), onPressed: _save)]),
      body: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          DropdownButtonFormField<String>(
            value: dateFormat,
            decoration: const InputDecoration(labelText: 'Date Format'),
            items: formats.map((f) => DropdownMenuItem(value: f, child: Text(f))).toList(),
            onChanged: (v) => setState(() => dateFormat = v ?? dateFormat),
          ),
          const SizedBox(height: 10),
          DropdownButtonFormField<String>(
            value: mode,
            decoration: const InputDecoration(labelText: 'Accounting Mode'),
            items: const ['Simple', 'Trading'].map((m) => DropdownMenuItem(value: m, child: Text(m))).toList(),
            onChanged: (v) => setState(() => mode = v ?? mode),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(child: TextField(controller: drCtrl, decoration: const InputDecoration(labelText: 'Debit String'))),
              const SizedBox(width: 8),
              Expanded(child: TextField(controller: crCtrl, decoration: const InputDecoration(labelText: 'Credit String'))),
            ],
          ),
          const SizedBox(height: 10),
          DropdownButtonFormField<String>(
            value: drCrPos,
            decoration: const InputDecoration(labelText: 'Dr/Cr Position'),
            items: const ['Prefix', 'Suffix'].map((p) => DropdownMenuItem(value: p, child: Text(p))).toList(),
            onChanged: (v) => setState(() => drCrPos = v ?? drCrPos),
          ),
          const SizedBox(height: 10),
          TextField(controller: multCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Multiplier In Print')),
          const SizedBox(height: 18),
          ElevatedButton(onPressed: _save, child: const Text('SAVE SETTINGS')),
        ],
      ),
    );
  }
}

class TodosScreen extends StatefulWidget {
  const TodosScreen({super.key});

  @override
  State<TodosScreen> createState() => _TodosScreenState();
}

class _TodosScreenState extends State<TodosScreen> {
  List<dynamic> todos = [];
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
    final list = await app.local.getEntities(cid, 'todo');
    if (mounted) setState(() => todos = list);
  }

  void _addDialog() {
    final detailsCtrl = TextEditingController();
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Add ToDo / Reminder'),
        content: TextField(controller: detailsCtrl, decoration: const InputDecoration(labelText: 'Details *')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('CANCEL')),
          ElevatedButton(
            onPressed: () async {
              if (detailsCtrl.text.trim().isEmpty) {
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Please enter ToDo details.')));
                return;
              }
              final body = {
                'todo_date': DateTime.now().toIso8601String(),
                'details': detailsCtrl.text.trim(),
                'is_completed': false,
              };
              await context.read<AppState>().saveEntityLocalFirst(
                entity: 'todo',
                record: Map<String, dynamic>.from(body),
                pushPayload: body,
              );
              if (mounted) Navigator.pop(context);
              _loadLocal();
            },
            child: const Text('SAVE'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    return Scaffold(
      appBar: const LegacyAppBar(title: 'ToDo & Reminders'),
      body: ListView.separated(
        itemCount: todos.length,
        separatorBuilder: (_, __) => const Divider(height: 1),
        itemBuilder: (_, i) {
          final t = Map<String, dynamic>.from(todos[i]);
          return CheckboxListTile(
            value: t['is_completed'] == true,
            title: Text(t['details'].toString()),
            subtitle: Text(app.formatDate(t['todo_date'])),
            onChanged: (v) async {
              t['is_completed'] = v == true;
              await app.saveEntityLocalFirst(
                entity: 'todo',
                existingId: t['id'],
                record: t,
                pushPayload: {'is_completed': v == true, 'details': t['details']},
              );
              _loadLocal();
            },
          );
        },
      ),
      floatingActionButton: FloatingActionButton(onPressed: _addDialog, child: const Icon(Icons.add)),
    );
  }
}

class CompanyUsersScreen extends StatefulWidget {
  const CompanyUsersScreen({super.key});

  @override
  State<CompanyUsersScreen> createState() => _CompanyUsersScreenState();
}

class _CompanyUsersScreenState extends State<CompanyUsersScreen> {
  List<dynamic> users = [];
  bool loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final res = await context.read<AppState>().api.get('/company/users');
      if (mounted) {
        setState(() {
          users = List<dynamic>.from(res['users'] ?? []);
          loading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => loading = false);
    }
  }

  void _addUser() {
    final emailCtrl = TextEditingController();
    String role = 'Limited';
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Share Company Access'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: emailCtrl, decoration: const InputDecoration(labelText: 'User Email *')),
            const SizedBox(height: 8),
            DropdownButtonFormField<String>(
              value: role,
              items: const ['Admin', 'Limited'].map((r) => DropdownMenuItem(value: r, child: Text(r))).toList(),
              onChanged: (v) => role = v ?? 'Limited',
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('CANCEL')),
          ElevatedButton(
            onPressed: () async {
              final email = emailCtrl.text.trim();
              if (email.isEmpty || !email.contains('@')) {
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Please enter a valid user email.')));
                return;
              }
              try {
                await context.read<AppState>().api.post('/company/users', {
                  'email': email,
                  'access_type': role,
                });
                if (mounted) {
                  Navigator.pop(context);
                  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('User access updated!')));
                }
                _load();
              } catch (e) {
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Failed: $e')));
                }
              }
            },
            child: const Text('SHARE'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const LegacyAppBar(title: 'Company Users'),
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : ListView.separated(
              itemCount: users.length,
              separatorBuilder: (_, __) => const Divider(height: 1),
              itemBuilder: (_, i) {
                final u = Map<String, dynamic>.from(users[i]);
                return ListTile(
                  title: Text(u['user_name']?.toString() ?? u['email'].toString()),
                  subtitle: Text(u['email']?.toString() ?? ''),
                  trailing: Chip(label: Text(u['access_type'].toString())),
                );
              },
            ),
      floatingActionButton: FloatingActionButton(onPressed: _addUser, child: const Icon(Icons.person_add)),
    );
  }
}
