import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/state/app_state.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/safe_cast.dart';

class OrdersTabScreen extends StatefulWidget {
  final int initialTab;
  const OrdersTabScreen({super.key, this.initialTab = 0});

  @override
  State<OrdersTabScreen> createState() => _OrdersTabScreenState();
}

class _OrdersTabScreenState extends State<OrdersTabScreen> with SingleTickerProviderStateMixin {
  late TabController tabs;
  List<dynamic> orders = [];
  List<dynamic> ledgers = [];
  List<dynamic> items = [];
  int _rev = -1;

  @override
  void initState() {
    super.initState();
    tabs = TabController(length: 2, vsync: this, initialIndex: widget.initialTab);
  }

  @override
  void dispose() {
    tabs.dispose();
    super.dispose();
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
    final oAll = await app.local.getEntities(cid, 'order');
    final lAll = await app.local.getEntities(cid, 'ledger');
    final iAll = await app.local.getEntities(cid, 'item');
    if (mounted) {
      setState(() {
        orders = oAll;
        ledgers = lAll.where((l) => l['is_group'] != true).toList();
        items = iAll.where((i) => i['is_group'] != true).toList();
      });
    }
  }

  void _addOrderDialog() {
    final type = tabs.index == 0 ? 'order' : 'vendor';
    int? partyId = ledgers.isNotEmpty ? ledgers.first['id'] : null;
    int? itemId = items.isNotEmpty ? items.first['id'] : null;
    final itemNameCtrl = TextEditingController(text: items.isNotEmpty ? items.first['name'].toString() : '');
    final qtyCtrl = TextEditingController(text: '1');
    final noteCtrl = TextEditingController();
    final dueDate = DateTime.now().add(const Duration(days: 7));

    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(type == 'order' ? 'New Order' : 'New Vendor Order'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (ledgers.isNotEmpty)
                DropdownButtonFormField<int>(
                  value: partyId,
                  decoration: const InputDecoration(labelText: 'Party'),
                  items: ledgers.map((l) => DropdownMenuItem<int>(value: l['id'], child: Text(l['name'].toString()))).toList(),
                  onChanged: (v) => partyId = v,
                ),
              const SizedBox(height: 8),
              if (items.isNotEmpty)
                DropdownButtonFormField<int>(
                  value: itemId,
                  decoration: const InputDecoration(labelText: 'Select Item'),
                  items: items.map((i) => DropdownMenuItem<int>(value: i['id'], child: Text(i['name'].toString()))).toList(),
                  onChanged: (v) {
                    itemId = v;
                    final m = items.firstWhere((e) => e['id'] == v);
                    itemNameCtrl.text = m['name'].toString();
                  },
                ),
              const SizedBox(height: 8),
              TextField(controller: itemNameCtrl, decoration: const InputDecoration(labelText: 'Item Name *')),
              const SizedBox(height: 8),
              TextField(controller: qtyCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Quantity')),
              const SizedBox(height: 8),
              TextField(controller: noteCtrl, decoration: const InputDecoration(labelText: 'Note')),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('CANCEL')),
          ElevatedButton(
            onPressed: () async {
              if (itemNameCtrl.text.trim().isEmpty) {
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Please enter Item Name.')));
                return;
              }
              final partyObj = ledgers.firstWhere((l) => toIntOrNull(l['id']) == partyId, orElse: () => {'name': 'Party'});
              final body = {
                'order_type': type,
                'order_date': DateTime.now().toIso8601String(),
                'due_date': dueDate.toIso8601String(),
                'party_ledger_id': partyId,
                'note': noteCtrl.text.trim(),
                'status': 'Pending',
                'items': [
                  {'item_id': itemId, 'item_name': itemNameCtrl.text.trim(), 'quantity': double.tryParse(qtyCtrl.text) ?? 1},
                ],
              };
              final rec = Map<String, dynamic>.from(body)..['party'] = partyObj;
              await context.read<AppState>().saveEntityLocalFirst(
                entity: 'order',
                record: rec,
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

  Widget _orderList(String type) {
    final app = context.watch<AppState>();
    final filtered = orders.where((o) => (o['order_type'] ?? 'order') == type).toList();
    if (filtered.isEmpty) return const Center(child: Text('No orders found.'));
    return ListView.separated(
      itemCount: filtered.length,
      separatorBuilder: (_, __) => const Divider(height: 1),
      itemBuilder: (_, i) {
        final o = Map<String, dynamic>.from(filtered[i]);
        final oItems = (o['items'] as List?) ?? [];
        return ListTile(
          title: Text(o['party']?['name']?.toString() ?? 'Order #${o['id']}', style: const TextStyle(fontWeight: FontWeight.bold)),
          subtitle: Text('Due: ${app.formatDate(o['due_date'])} | Items: ${oItems.length} | ${o['note'] ?? ''}'),
          trailing: DropdownButton<String>(
            value: const ['Pending', 'In Progress', 'Completed', 'Cancelled'].contains(o['status']?.toString())
                ? o['status'].toString()
                : 'Pending',
            items: const ['Pending', 'In Progress', 'Completed', 'Cancelled'].map((s) => DropdownMenuItem(value: s, child: Text(s))).toList(),
            onChanged: (val) async {
              o['status'] = val;
              await app.saveEntityLocalFirst(
                entity: 'order',
                existingId: toIntOrNull(o['id']),
                record: o,
                pushPayload: {'status': val, 'note': o['note']},
              );
              _loadLocal();
            },
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    return Scaffold(
      appBar: LegacyAppBar(title: (app.activeCompany?['name'] ?? '').toString(), subtitle: 'Orders & Vendors'),
      body: Column(
        children: [
          Container(
            color: AppTheme.primaryDark,
            child: TabBar(
              controller: tabs,
              indicatorColor: AppTheme.fabAmber,
              labelColor: Colors.white,
              tabs: const [Tab(text: 'ORDER FORM'), Tab(text: 'VENDOR')],
            ),
          ),
          Expanded(
            child: TabBarView(controller: tabs, children: [_orderList('order'), _orderList('vendor')]),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(onPressed: _addOrderDialog, child: const Icon(Icons.add)),
    );
  }
}
