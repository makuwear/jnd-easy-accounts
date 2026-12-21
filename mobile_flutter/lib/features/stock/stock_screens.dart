import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/state/app_state.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/safe_cast.dart';

class StockGroupsScreen extends StatefulWidget {
  const StockGroupsScreen({super.key});

  @override
  State<StockGroupsScreen> createState() => _StockGroupsScreenState();
}

class _StockGroupsScreenState extends State<StockGroupsScreen> {
  List<dynamic> groups = [];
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
    final all = await app.local.getEntities(cid, 'item');
    final list = all.where((i) => toBool(i['is_group'])).toList()
      ..sort((a, b) => (a['name'] ?? '').toString().compareTo((b['name'] ?? '').toString()));
    if (mounted) setState(() => groups = list);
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
      body: ListView.separated(
        itemCount: groups.length + 1,
        separatorBuilder: (_, __) => const Divider(height: 1),
        itemBuilder: (_, i) {
          if (i == 0) {
            return ListTile(
              tileColor: AppTheme.whiteSmoke,
              title: const Text('ALL ITEMS', style: TextStyle(fontWeight: FontWeight.bold, color: AppTheme.primaryDark)),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ItemsListScreen())).then((_) => _loadLocal()),
            );
          }
          final g = Map<String, dynamic>.from(groups[i - 1]);
          return ListTile(
            title: Text((g['name'] ?? '').toString(), style: const TextStyle(fontWeight: FontWeight.bold)),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => ItemsListScreen(groupId: g['id'], groupName: g['name']?.toString())),
            ).then((_) => _loadLocal()),
            onLongPress: () async {
              await Navigator.push(context, MaterialPageRoute(builder: (_) => AddEditItemScreen(isGroup: true, item: g)));
              _loadLocal();
            },
          );
        },
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () async {
          await Navigator.push(context, MaterialPageRoute(builder: (_) => const AddEditItemScreen(isGroup: true)));
          _loadLocal();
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
  List<dynamic> allItems = [];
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
    final all = await app.local.getEntities(cid, 'item');
    final list = all.where((i) {
      if (toBool(i['is_group'])) return false;
      if (widget.groupId != null && toIntOrNull(i['under_id']) != widget.groupId) return false;
      return true;
    }).toList()
      ..sort((a, b) => (a['name'] ?? '').toString().compareTo((b['name'] ?? '').toString()));
    if (mounted) setState(() => allItems = list);
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final items = search.trim().isEmpty
        ? allItems
        : allItems.where((i) => (i['name'] ?? '').toString().toLowerCase().contains(search.trim().toLowerCase())).toList();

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
              onChanged: (v) => setState(() => search = v),
            ),
          ),
          Expanded(
            child: ListView.separated(
              itemCount: items.length,
              separatorBuilder: (_, __) => const Divider(height: 1),
              itemBuilder: (_, i) {
                final it = Map<String, dynamic>.from(items[i]);
                return ListTile(
                  title: Text((it['name'] ?? '').toString(), style: const TextStyle(fontWeight: FontWeight.bold)),
                  subtitle: Text('Rate: ${app.formatAmount(it['price_currency1'])} | HSN: ${it['hsn_sac_code'] ?? '-'} | Tax: ${it['tax_rate'] ?? 0}%'),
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
          await Navigator.push(context, MaterialPageRoute(builder: (_) => AddEditItemScreen(isGroup: false, initialGroupId: widget.groupId)));
          _loadLocal();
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
      underId = toIntOrNull(it['under_id']);
    } else {
      underId = widget.initialGroupId;
    }
    _loadGroups();
  }

  Future<void> _loadGroups() async {
    final app = context.read<AppState>();
    final cid = app.api.companyId;
    if (cid == null) return;
    final all = await app.local.getEntities(cid, 'item');
    if (mounted) setState(() => groups = all.where((i) => toBool(i['is_group'])).toList());
  }

  Future<void> _save() async {
    if (nameCtrl.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(widget.isGroup ? 'Please enter Item Group Name.' : 'Please enter Item Name.')),
      );
      return;
    }
    setState(() => saving = true);
    final app = context.read<AppState>();
    final gross = double.tryParse(grossStockCtrl.text) ?? 0;
    final nett = double.tryParse(nettStockCtrl.text) ?? 0;
    final body = {
      'name': nameCtrl.text.trim(),
      'is_group': widget.isGroup,
      'under_id': underId ?? 0,
      'price_currency1': double.tryParse(priceCtrl.text) ?? 0,
      'extra_charge_rate1': double.tryParse(extraRateCtrl.text) ?? 0,
      'unit_display_name': unitCtrl.text.trim(),
      'hsn_sac_code': hsnCtrl.text.trim(),
      'tax_rate': double.tryParse(taxRateCtrl.text) ?? 0,
      'gross_opening_stock': gross,
      'nett_opening_stock': nett,
      'remark': remarkCtrl.text.trim(),
    };
    final localRec = Map<String, dynamic>.from(body)
      ..['gross_quantity'] = widget.item?['gross_quantity'] ?? gross
      ..['nett_quantity'] = widget.item?['nett_quantity'] ?? nett;

    await app.saveEntityLocalFirst(
      entity: 'item',
      existingId: widget.item?['id'],
      record: localRec,
      pushPayload: body,
    );
    if (mounted) Navigator.pop(context, true);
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
    final list = await app.local.getEntities(cid, 'unit');
    if (mounted) setState(() => units = list);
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
              if (nameCtrl.text.trim().isEmpty) {
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Please enter Unit Name.')));
                return;
              }
              final body = {'name': nameCtrl.text.trim(), 'short_name': shortCtrl.text.trim(), 'unit_precision': int.tryParse(precCtrl.text) ?? 3};
              await context.read<AppState>().saveEntityLocalFirst(
                entity: 'unit',
                existingId: toIntOrNull(u?['id']),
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
    return Scaffold(
      appBar: const LegacyAppBar(title: 'Units & Precision'),
      body: ListView.separated(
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
                await context.read<AppState>().deleteEntityLocalFirst(entity: 'unit', id: u['id']);
                _loadLocal();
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

  @override
  void initState() {
    super.initState();
    _loadLocal();
  }

  Future<void> _loadLocal() async {
    final app = context.read<AppState>();
    final cid = app.api.companyId;
    if (cid == null) return;
    final pAll = await app.local.getEntities(cid, 'price_list');
    final iAll = await app.local.getEntities(cid, 'item');
    if (mounted) {
      setState(() {
        prices = pAll.where((p) => toIntOrNull(p['ledger_id']) == toIntOrNull(widget.ledger['id'])).toList();
        items = iAll.where((i) => !toBool(i['is_group'])).toList();
      });
    }
  }

  void _addPriceDialog() {
    if (items.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Create an item in Stock first.')));
      return;
    }
    int? selectedItemId = toIntOrNull(items.first['id']);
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
              value: items.any((i) => toIntOrNull(i['id']) == selectedItemId) ? selectedItemId : null,
              items: items.map((i) => DropdownMenuItem<int>(value: toInt(i['id']), child: Text(i['name'].toString()))).toList(),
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
              final body = {
                'ledger_id': toInt(widget.ledger['id']),
                'item_id': selectedItemId,
                'price_currency1': double.tryParse(priceCtrl.text) ?? 0,
                'extra_charge_rate1': double.tryParse(extraCtrl.text) ?? 0,
              };
              await context.read<AppState>().saveEntityLocalFirst(
                entity: 'price_list',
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
      appBar: LegacyAppBar(title: widget.ledger['name'].toString(), subtitle: 'Party-wise Price List'),
      body: ListView.separated(
        itemCount: prices.length,
        separatorBuilder: (_, __) => const Divider(height: 1),
        itemBuilder: (_, i) {
          final p = Map<String, dynamic>.from(prices[i]);
          final item = items.firstWhere((e) => toIntOrNull(e['id']) == toIntOrNull(p['item_id']), orElse: () => {'name': 'Item #${p['item_id']}'});
          return ListTile(
            title: Text(item['name'].toString()),
            subtitle: Text('Extra: ${p['extra_charge_rate1']}'),
            trailing: Text(app.formatAmount(p['price_currency1']), style: const TextStyle(fontWeight: FontWeight.bold)),
          );
        },
      ),
      floatingActionButton: FloatingActionButton(onPressed: _addPriceDialog, child: const Icon(Icons.add)),
    );
  }
}
