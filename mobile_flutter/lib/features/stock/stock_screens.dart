import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/state/app_state.dart';
import '../../core/theme/app_theme.dart';

class StockGroupsScreen extends StatefulWidget {
  const StockGroupsScreen({super.key});

  @override
  State<StockGroupsScreen> createState() => _StockGroupsScreenState();
}

class _StockGroupsScreenState extends State<StockGroupsScreen> {
  List<dynamic> groups = [];
  bool loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => loading = true);
    try {
      final res = await context.read<AppState>().api.get('/items', query: {'is_group': 'true'});
      groups = List<dynamic>.from(res['items'] ?? []);
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    return Scaffold(
      appBar: LegacyAppBar(
        title: (app.activeCompany?['name'] ?? '').toString(),
        subtitle: 'Stock / Item Groups',
        actions: [
          IconButton(
            icon: const Icon(Icons.list),
            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ItemsListScreen())),
          ),
        ],
      ),
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : ListView.separated(
              itemCount: groups.length + 1,
              separatorBuilder: (_, __) => const Divider(height: 1),
              itemBuilder: (_, i) {
                if (i == 0) {
                  return ListTile(
                    tileColor: AppTheme.whiteSmoke,
                    title: const Text('ALL ITEMS', style: TextStyle(fontWeight: FontWeight.bold, color: AppTheme.primaryDark)),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ItemsListScreen())).then((_) => _load()),
                  );
                }
                final g = Map<String, dynamic>.from(groups[i - 1]);
                return ListTile(
                  title: Text((g['name'] ?? '').toString(), style: const TextStyle(fontWeight: FontWeight.bold)),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => ItemsListScreen(groupId: g['id'], groupName: g['name']?.toString())),
                  ).then((_) => _load()),
                  onLongPress: () async {
                    await Navigator.push(context, MaterialPageRoute(builder: (_) => AddEditItemScreen(isGroup: true, item: g)));
                    _load();
                  },
                );
              },
            ),
      floatingActionButton: FloatingActionButton(
        onPressed: () async {
          await Navigator.push(context, MaterialPageRoute(builder: (_) => const AddEditItemScreen(isGroup: true)));
          _load();
        },
        child: const Icon(Icons.add),
      ),
    );
  }
}

class ItemsListScreen extends StatefulWidget {
  final int? groupId;
  final String? groupName;
  const ItemsListScreen({super.key, this.groupId, this.groupName});

  @override
  State<ItemsListScreen> createState() => _ItemsListScreenState();
}

class _ItemsListScreenState extends State<ItemsListScreen> {
  List<dynamic> items = [];
  bool loading = true;
  String search = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => loading = true);
    try {
      final res = await context.read<AppState>().api.get('/items', query: {
        'is_group': 'false',
        if (widget.groupId != null) 'under_id': widget.groupId,
        'search': search,
      });
      items = List<dynamic>.from(res['items'] ?? []);
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    return Scaffold(
      appBar: LegacyAppBar(
        title: (app.activeCompany?['name'] ?? '').toString(),
        subtitle: widget.groupName ?? 'Items',
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(8),
            child: TextField(
              decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'Search Item...'),
              onChanged: (v) {
                search = v;
                _load();
              },
            ),
          ),
          Expanded(
            child: loading
                ? const Center(child: CircularProgressIndicator())
                : ListView.separated(
                    itemCount: items.length,
                    separatorBuilder: (_, __) => const Divider(height: 1),
                    itemBuilder: (_, i) {
                      final it = Map<String, dynamic>.from(items[i]);
                      return ListTile(
                        title: Text((it['name'] ?? '').toString(), style: const TextStyle(fontWeight: FontWeight.bold)),
                        subtitle: Text('Rate: ${app.formatAmount((it['price_currency1'] ?? 0) as num)} | HSN: ${it['hsn_sac_code'] ?? '-'} | Tax: ${it['tax_rate'] ?? 0}%'),
                        trailing: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text('G: ${it['gross_quantity'] ?? 0} ${it['unit_display_name'] ?? ''}', style: const TextStyle(fontSize: 11)),
                            Text('N: ${it['nett_quantity'] ?? 0} ${it['unit_display_name'] ?? ''}', style: const TextStyle(fontWeight: FontWeight.bold, color: AppTheme.primaryDark)),
                          ],
                        ),
                        onTap: () async {
                          await Navigator.push(context, MaterialPageRoute(builder: (_) => AddEditItemScreen(isGroup: false, item: it)));
                          _load();
                        },
                      );
                    },
                  ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () async {
          await Navigator.push(context, MaterialPageRoute(builder: (_) => AddEditItemScreen(isGroup: false, initialGroupId: widget.groupId)));
          _load();
        },
        child: const Icon(Icons.add),
      ),
    );
  }
}

class AddEditItemScreen extends StatefulWidget {
  final bool isGroup;
  final Map<String, dynamic>? item;
  final int? initialGroupId;
  const AddEditItemScreen({super.key, required this.isGroup, this.item, this.initialGroupId});

  @override
  State<AddEditItemScreen> createState() => _AddEditItemScreenState();
}

class _AddEditItemScreenState extends State<AddEditItemScreen> {
  final nameCtrl = TextEditingController();
  final priceCtrl = TextEditingController(text: '0');
  final extraRateCtrl = TextEditingController(text: '0');
  final unitCtrl = TextEditingController(text: 'gm');
  final hsnCtrl = TextEditingController(text: '71131910');
  final taxRateCtrl = TextEditingController(text: '3.0');
  final grossStockCtrl = TextEditingController(text: '0');
  final nettStockCtrl = TextEditingController(text: '0');
  final remarkCtrl = TextEditingController();
  int? underId;
  List<dynamic> groups = [];
  bool saving = false;

  @override
  void initState() {
    super.initState();
    final it = widget.item;
    if (it != null) {
      nameCtrl.text = (it['name'] ?? '').toString();
      priceCtrl.text = (it['price_currency1'] ?? 0).toString();
      extraRateCtrl.text = (it['extra_charge_rate1'] ?? 0).toString();
      unitCtrl.text = (it['unit_display_name'] ?? 'gm').toString();
      hsnCtrl.text = (it['hsn_sac_code'] ?? '').toString();
      taxRateCtrl.text = (it['tax_rate'] ?? 0).toString();
      grossStockCtrl.text = (it['gross_opening_stock'] ?? 0).toString();
      nettStockCtrl.text = (it['nett_opening_stock'] ?? 0).toString();
      remarkCtrl.text = (it['remark'] ?? '').toString();
      underId = it['under_id'];
    } else {
      underId = widget.initialGroupId;
    }
    _loadGroups();
  }

  Future<void> _loadGroups() async {
    final res = await context.read<AppState>().api.get('/items', query: {'is_group': 'true'});
    if (mounted) setState(() => groups = List<dynamic>.from(res['items'] ?? []));
  }

  Future<void> _save() async {
    if (nameCtrl.text.trim().isEmpty) return;
    setState(() => saving = true);
    final api = context.read<AppState>().api;
    final body = {
      'name': nameCtrl.text.trim(),
      'is_group': widget.isGroup,
      'under_id': underId ?? 0,
      'price_currency1': double.tryParse(priceCtrl.text) ?? 0,
      'extra_charge_rate1': double.tryParse(extraRateCtrl.text) ?? 0,
      'unit_display_name': unitCtrl.text.trim(),
      'hsn_sac_code': hsnCtrl.text.trim(),
      'tax_rate': double.tryParse(taxRateCtrl.text) ?? 0,
      'gross_opening_stock': double.tryParse(grossStockCtrl.text) ?? 0,
      'nett_opening_stock': double.tryParse(nettStockCtrl.text) ?? 0,
      'remark': remarkCtrl.text.trim(),
    };
    try {
      if (widget.item == null) {
        await api.post('/items', body);
      } else {
        await api.put('/items/${widget.item!['id']}', body);
      }
      if (mounted) Navigator.pop(context, true);
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: LegacyAppBar(
        title: widget.isGroup ? 'Item Group' : 'Item Master',
        subtitle: widget.item == null ? 'Add' : 'Edit',
        actions: [IconButton(icon: const Icon(Icons.save), onPressed: saving ? null : _save)],
      ),
      body: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          TextField(controller: nameCtrl, decoration: InputDecoration(labelText: widget.isGroup ? 'Item Group Name *' : 'Item Name *')),
          const SizedBox(height: 10),
          if (!widget.isGroup) ...[
            if (groups.isNotEmpty)
              DropdownButtonFormField<int>(
                value: groups.any((g) => g['id'] == underId) ? underId : null,
                decoration: const InputDecoration(labelText: 'Item Group'),
                items: groups.map((g) => DropdownMenuItem<int>(value: g['id'], child: Text(g['name'].toString()))).toList(),
                onChanged: (v) => setState(() => underId = v),
              ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(child: TextField(controller: priceCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Rate / Price'))),
                const SizedBox(width: 8),
                Expanded(child: TextField(controller: extraRateCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Extra Charge Rate'))),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(child: TextField(controller: unitCtrl, decoration: const InputDecoration(labelText: 'Unit Short Name'))),
                const SizedBox(width: 8),
                Expanded(child: TextField(controller: hsnCtrl, decoration: const InputDecoration(labelText: 'HSN / SAC'))),
                const SizedBox(width: 8),
                Expanded(child: TextField(controller: taxRateCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Tax %'))),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(child: TextField(controller: grossStockCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Gross Opening Stock'))),
                const SizedBox(width: 8),
                Expanded(child: TextField(controller: nettStockCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Nett Opening Stock'))),
              ],
            ),
            const SizedBox(height: 10),
            TextField(controller: remarkCtrl, decoration: const InputDecoration(labelText: 'Remark')),
          ],
          const SizedBox(height: 18),
          SizedBox(height: 44, child: ElevatedButton(onPressed: saving ? null : _save, child: const Text('SAVE'))),
        ],
      ),
    );
  }
}

class UnitsListScreen extends StatefulWidget {
  const UnitsListScreen({super.key});

  @override
  State<UnitsListScreen> createState() => _UnitsListScreenState();
}

class _UnitsListScreenState extends State<UnitsListScreen> {
  List<dynamic> units = [];
  bool loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => loading = true);
    final res = await context.read<AppState>().api.get('/units');
    if (mounted) {
      setState(() {
        units = List<dynamic>.from(res['units'] ?? []);
        loading = false;
      });
    }
  }

  void _addDialog([Map<String, dynamic>? u]) {
    final nameCtrl = TextEditingController(text: (u?['name'] ?? '').toString());
    final shortCtrl = TextEditingController(text: (u?['short_name'] ?? '').toString());
    final precCtrl = TextEditingController(text: (u?['unit_precision'] ?? 3).toString());
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(u == null ? 'Add Unit' : 'Edit Unit'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Unit Name')),
            const SizedBox(height: 8),
            TextField(controller: shortCtrl, decoration: const InputDecoration(labelText: 'Short Name')),
            const SizedBox(height: 8),
            TextField(controller: precCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Precision')),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('CANCEL')),
          ElevatedButton(
            onPressed: () async {
              final body = {'name': nameCtrl.text, 'short_name': shortCtrl.text, 'unit_precision': int.tryParse(precCtrl.text) ?? 3};
              if (u == null) {
                await context.read<AppState>().api.post('/units', body);
              } else {
                await context.read<AppState>().api.put('/units/${u['id']}', body);
              }
              if (mounted) Navigator.pop(context);
              _load();
            },
            child: const Text('SAVE'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const LegacyAppBar(title: 'Units & Precision'),
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : ListView.separated(
              itemCount: units.length,
              separatorBuilder: (_, __) => const Divider(height: 1),
              itemBuilder: (_, i) {
                final u = Map<String, dynamic>.from(units[i]);
                return ListTile(
                  title: Text('${u['name']} (${u['short_name']})'),
                  subtitle: Text('Precision: ${u['unit_precision']}'),
                  onTap: () => _addDialog(u),
                  trailing: IconButton(
                    icon: const Icon(Icons.delete, color: Colors.red),
                    onPressed: () async {
                      await context.read<AppState>().api.delete('/units/${u['id']}');
                      _load();
                    },
                  ),
                );
              },
            ),
      floatingActionButton: FloatingActionButton(onPressed: () => _addDialog(), child: const Icon(Icons.add)),
    );
  }
}

class PartyPriceListScreen extends StatefulWidget {
  final Map<String, dynamic> ledger;
  const PartyPriceListScreen({super.key, required this.ledger});

  @override
  State<PartyPriceListScreen> createState() => _PartyPriceListScreenState();
}

class _PartyPriceListScreenState extends State<PartyPriceListScreen> {
  List<dynamic> prices = [];
  List<dynamic> items = [];
  bool loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => loading = true);
    final api = context.read<AppState>().api;
    final pRes = await api.get('/price-list', query: {'ledger_id': widget.ledger['id']});
    final iRes = await api.get('/items', query: {'is_group': 'false'});
    if (mounted) {
      setState(() {
        prices = List<dynamic>.from(pRes['price_list'] ?? []);
        items = List<dynamic>.from(iRes['items'] ?? []);
        loading = false;
      });
    }
  }

  void _addPriceDialog() {
    int? selectedItemId = items.isNotEmpty ? items.first['id'] : null;
    final priceCtrl = TextEditingController();
    final extraCtrl = TextEditingController(text: '0');
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Set Party Item Price'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            DropdownButtonFormField<int>(
              value: selectedItemId,
              items: items.map((i) => DropdownMenuItem<int>(value: i['id'], child: Text(i['name'].toString()))).toList(),
              onChanged: (v) => selectedItemId = v,
            ),
            const SizedBox(height: 8),
            TextField(controller: priceCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Price')),
            const SizedBox(height: 8),
            TextField(controller: extraCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Extra Charge Rate')),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('CANCEL')),
          ElevatedButton(
            onPressed: () async {
              if (selectedItemId == null) return;
              await context.read<AppState>().api.post('/price-list', {
                'ledger_id': widget.ledger['id'],
                'item_id': selectedItemId,
                'price_currency1': double.tryParse(priceCtrl.text) ?? 0,
                'extra_charge_rate1': double.tryParse(extraCtrl.text) ?? 0,
              });
              if (mounted) Navigator.pop(context);
              _load();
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
      appBar: LegacyAppBar(title: widget.ledger['name'].toString(), subtitle: 'Party-wise Price List'),
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : ListView.separated(
              itemCount: prices.length,
              separatorBuilder: (_, __) => const Divider(height: 1),
              itemBuilder: (_, i) {
                final p = Map<String, dynamic>.from(prices[i]);
                final item = items.firstWhere((e) => e['id'] == p['item_id'], orElse: () => {'name': 'Item #${p['item_id']}'});
                return ListTile(
                  title: Text(item['name'].toString()),
                  subtitle: Text('Extra: ${p['extra_charge_rate1']}'),
                  trailing: Text(app.formatAmount((p['price_currency1'] ?? 0) as num), style: const TextStyle(fontWeight: FontWeight.bold)),
                );
              },
            ),
      floatingActionButton: FloatingActionButton(onPressed: _addPriceDialog, child: const Icon(Icons.add)),
    );
  }
}
