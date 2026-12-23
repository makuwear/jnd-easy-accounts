import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/state/app_state.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/safe_cast.dart';

/// Exact 1:1 replica of NewStockView.java + newstockview.xml + customiselistforitemgroup.xml
class StockGroupsScreen extends StatefulWidget {
  const StockGroupsScreen({super.key});

  @override
  State<StockGroupsScreen> createState() => _StockGroupsScreenState();
}

class _StockGroupsScreenState extends State<StockGroupsScreen> {
  List<dynamic> groups = [];
  List<dynamic> items = [];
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
    final all = await app.local.getEntities(cid, 'item');
    final grp = all.where((i) => toBool(i['is_group'])).toList()
      ..sort((a, b) => (a['name'] ?? '').toString().compareTo((b['name'] ?? '').toString()));
    final itms = all.where((i) => !toBool(i['is_group'])).toList();
    if (mounted) {
      setState(() {
        groups = grp;
        items = itms;
      });
    }
  }

  double _groupGross(int groupId) => items
      .where((i) => toIntOrNull(i['under_id']) == groupId)
      .fold(0.0, (s, i) => s + toDouble(i['gross_quantity']));

  double _groupNett(int groupId) => items
      .where((i) => toIntOrNull(i['under_id']) == groupId)
      .fold(0.0, (s, i) => s + toDouble(i['nett_quantity']));

  void _showGroupContext(Map<String, dynamic> g) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: Text((g['name'] ?? '').toString(), style: const TextStyle(fontWeight: FontWeight.bold)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.edit, color: AppTheme.primaryDark),
              title: const Text('Edit'),
              onTap: () async {
                Navigator.pop(context);
                await Navigator.push(context, MaterialPageRoute(builder: (_) => AddEditItemScreen(isGroup: true, item: g)));
                _loadLocal();
              },
            ),
            ListTile(
              leading: const Icon(Icons.delete, color: Colors.red),
              title: const Text('Delete', style: TextStyle(color: Colors.red)),
              onTap: () async {
                Navigator.pop(context);
                await context.read<AppState>().deleteEntityLocalFirst(entity: 'item', id: toInt(g['id']));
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
    final filtered = search.trim().isEmpty
        ? groups
        : groups.where((g) => (g['name'] ?? '').toString().toLowerCase().contains(search.trim().toLowerCase())).toList();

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
                  hintText: 'Search Stock Group...',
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
              subtitle: 'Stock',
              actions: [
                IconButton(
                  icon: Image.asset('assets/icons/ic_search_black_24dp.png',
                      color: Colors.black, width: 22, height: 22, errorBuilder: (_, __, ___) => const Icon(Icons.search, color: Colors.black)),
                  onPressed: () => setState(() => searching = true),
                ),
                IconButton(
                  icon: const Icon(Icons.list, color: Colors.black),
                  tooltip: 'All Items',
                  onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ItemsListScreen())),
                ),
                IconButton(
                  icon: const Icon(Icons.close, color: Colors.black),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
      body: ListView.separated(
        itemCount: filtered.length + 1,
        separatorBuilder: (_, __) => const Divider(height: 1),
        itemBuilder: (_, i) {
          if (i == 0) {
            return ListTile(
              tileColor: AppTheme.whiteSmoke,
              title: const Text('ALL ITEMS', style: TextStyle(fontWeight: FontWeight.bold, color: AppTheme.primaryDark)),
              trailing: const Icon(Icons.chevron_right, color: AppTheme.primaryDark),
              onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ItemsListScreen())).then((_) => _loadLocal()),
            );
          }
          final g = Map<String, dynamic>.from(filtered[i - 1]);
          final gid = toInt(g['id']);
          final gross = _groupGross(gid);
          final nett = _groupNett(gid);
          return InkWell(
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => ItemsListScreen(groupId: gid, groupName: g['name']?.toString())),
            ).then((_) => _loadLocal()),
            onLongPress: () => _showGroupContext(g),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text((g['name'] ?? '').toString(), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.black)),
                  const SizedBox(height: 3),
                  Row(
                    children: [
                      const Text('Gross Quantity : ', style: TextStyle(fontSize: 13, color: Colors.black)),
                      Text(
                        '${gross >= 0 ? '+' : '-'} ${gross.abs().toStringAsFixed(3)} Gm',
                        style: TextStyle(fontSize: 13, color: gross < 0 ? AppTheme.debitRed : AppTheme.creditGreen),
                      ),
                    ],
                  ),
                  Row(
                    children: [
                      const Text('Nett Quantity: ', style: TextStyle(fontSize: 13, color: Colors.black)),
                      Text(
                        '${nett >= 0 ? '+' : '-'} ${nett.abs().toStringAsFixed(3)} Gm',
                        style: TextStyle(fontSize: 13, color: nett < 0 ? AppTheme.debitRed : AppTheme.creditGreen),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      ),
      floatingActionButton: LegacyFab(
        tooltip: 'Add Stock Group',
        onPressed: () async {
          await Navigator.push(context, MaterialPageRoute(builder: (_) => const AddEditItemScreen(isGroup: true)));
          _loadLocal();
        },
      ),
    );
  }
}

/// Exact 1:1 replica of ItemListView.java + itemlistview.xml + customiselistforitemlist.xml
class ItemsListScreen extends StatefulWidget {
  final int? groupId;
  final String? groupName;
  const ItemsListScreen({super.key, this.groupId, this.groupName});

  @override
  State<ItemsListScreen> createState() => _ItemsListScreenState();
}

class _ItemsListScreenState extends State<ItemsListScreen> {
  List<dynamic> allItems = [];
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
    final all = await app.local.getEntities(cid, 'item');
    final list = all.where((i) {
      if (toBool(i['is_group'])) return false;
      if (widget.groupId != null && toIntOrNull(i['under_id']) != widget.groupId) return false;
      return true;
    }).toList()
      ..sort((a, b) => (a['name'] ?? '').toString().compareTo((b['name'] ?? '').toString()));
    if (mounted) setState(() => allItems = list);
  }

  void _showItemContext(Map<String, dynamic> it) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: Text((it['name'] ?? '').toString(), style: const TextStyle(fontWeight: FontWeight.bold)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.edit, color: AppTheme.primaryDark),
              title: const Text('Edit'),
              onTap: () async {
                Navigator.pop(context);
                await Navigator.push(context, MaterialPageRoute(builder: (_) => AddEditItemScreen(isGroup: false, item: it)));
                _loadLocal();
              },
            ),
            ListTile(
              leading: const Icon(Icons.delete, color: Colors.red),
              title: const Text('Delete', style: TextStyle(color: Colors.red)),
              onTap: () async {
                Navigator.pop(context);
                await context.read<AppState>().deleteEntityLocalFirst(entity: 'item', id: toInt(it['id']));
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
    final items = search.trim().isEmpty
        ? allItems
        : allItems.where((i) => (i['name'] ?? '').toString().toLowerCase().contains(search.trim().toLowerCase())).toList();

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
                  hintText: 'Search Item...',
                  hintStyle: TextStyle(color: Colors.white70),
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                ),
                onChanged: (v) => setState(() => search = v),
              ),
            )
          : LegacyAppBar(
              title: widget.groupName ?? (app.activeCompany?['name'] ?? '').toString(),
              subtitle: 'Item List',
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
      body: items.isEmpty
          ? const Center(child: Text('No Items found. Tap + to add Item.'))
          : ListView.separated(
              itemCount: items.length,
              separatorBuilder: (_, __) => const Divider(height: 1),
              itemBuilder: (_, i) {
                final it = Map<String, dynamic>.from(items[i]);
                final unit = (it['unit_display_name'] ?? 'gm').toString();
                final gross = toDouble(it['gross_quantity']);
                final nett = toDouble(it['nett_quantity']);
                final rate = toDouble(it['price_currency1']);

                return InkWell(
                  onTap: () async {
                    await Navigator.push(context, MaterialPageRoute(builder: (_) => AddEditItemScreen(isGroup: false, item: it)));
                    _loadLocal();
                  },
                  onLongPress: () => _showItemContext(it),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Text(
                                (it['name'] ?? '').toString(),
                                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.black),
                              ),
                            ),
                            Text(
                              '$sym ${rate.toStringAsFixed(2)}',
                              style: const TextStyle(fontSize: 14, color: Colors.black, fontWeight: FontWeight.w600),
                            ),
                          ],
                        ),
                        const SizedBox(height: 3),
                        Row(
                          children: [
                            const Text('Gross Quantity: ', style: TextStyle(fontSize: 13, color: Colors.black)),
                            Text('${gross >= 0 ? '+' : '-'}${gross.abs().toStringAsFixed(3)} $unit',
                                style: TextStyle(fontSize: 13, color: gross < 0 ? AppTheme.debitRed : AppTheme.creditGreen)),
                          ],
                        ),
                        Row(
                          children: [
                            const Text('Nett Quantity: ', style: TextStyle(fontSize: 13, color: Colors.black)),
                            Text('${nett >= 0 ? '+' : '-'}${nett.abs().toStringAsFixed(3)} $unit',
                                style: TextStyle(fontSize: 13, color: nett < 0 ? AppTheme.debitRed : AppTheme.creditGreen)),
                          ],
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
      floatingActionButton: LegacyFab(
        tooltip: 'Add Item',
        onPressed: () async {
          await Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => AddEditItemScreen(isGroup: false, initialGroupId: widget.groupId)),
          );
          _loadLocal();
        },
      ),
    );
  }
}

/// Exact 1:1 replica of AddEditItemGroupView.java (activity_add_edit_item_group_view.xml) AND
/// AddEditItemForConfigView.java (additemforconfigview.xml)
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
  final grossStockCtrl = TextEditingController();
  final nettStockCtrl = TextEditingController();
  final priceCtrl = TextEditingController();
  final extraRateCtrl = TextEditingController();
  final hsnCtrl = TextEditingController(text: '71131910');
  final taxRateCtrl = TextEditingController(text: '3.0');
  final remarkCtrl = TextEditingController();

  int? underId;
  String selectedUnit = 'gm';
  String selectedCurrency = 'Rs';
  String selectedExtraCurrency = 'Rs';
  List<dynamic> groups = [];
  List<String> unitOptions = ['gm', 'pcs', 'kg'];
  List<String> currencyOptions = ['Rs'];
  bool saving = false;

  @override
  void initState() {
    super.initState();
    final it = widget.item;
    if (it != null) {
      nameCtrl.text = (it['name'] ?? '').toString();
      final gs = toDouble(it['gross_opening_stock']);
      final ns = toDouble(it['nett_opening_stock']);
      final pr = toDouble(it['price_currency1']);
      final er = toDouble(it['extra_charge_rate1']);
      grossStockCtrl.text = gs == 0 ? '' : gs.toString();
      nettStockCtrl.text = ns == 0 ? '' : ns.toString();
      priceCtrl.text = pr == 0 ? '' : pr.toString();
      extraRateCtrl.text = er == 0 ? '' : er.toString();
      selectedUnit = (it['unit_display_name'] ?? 'gm').toString();
      hsnCtrl.text = (it['hsn_sac_code'] ?? '').toString();
      taxRateCtrl.text = (it['tax_rate'] ?? 0).toString();
      remarkCtrl.text = (it['remark'] ?? '').toString();
      underId = toIntOrNull(it['under_id']);
    } else {
      underId = widget.initialGroupId;
    }
    _loadMasters();
  }

  Future<void> _loadMasters() async {
    final app = context.read<AppState>();
    final cid = app.api.companyId;
    if (cid == null) return;
    final allItems = await app.local.getEntities(cid, 'item');
    final allUnits = await app.local.getEntities(cid, 'unit');

    final uNames = allUnits
        .map((u) => (u['short_name'] ?? u['name'] ?? '').toString().trim())
        .where((s) => s.isNotEmpty)
        .toSet()
        .toList();
    if (!uNames.contains(selectedUnit) && selectedUnit.isNotEmpty) {
      uNames.insert(0, selectedUnit);
    }
    if (uNames.isEmpty) uNames.addAll(['gm', 'pcs', 'kg']);

    final curList = <String>[app.companyConfig['SC1'] ?? app.currencySymbol];
    final sc2 = app.companyConfig['SC2'] ?? '';
    final sc3 = app.companyConfig['SC3'] ?? '';
    if (sc2.isNotEmpty) curList.add(sc2);
    if (sc3.isNotEmpty) curList.add(sc3);

    if (mounted) {
      setState(() {
        groups = allItems.where((i) => toBool(i['is_group'])).toList()
          ..sort((a, b) => (a['name'] ?? '').toString().compareTo((b['name'] ?? '').toString()));
        unitOptions = uNames;
        currencyOptions = curList;
        selectedCurrency = curList.first;
        selectedExtraCurrency = curList.first;
      });
    }
  }

  Future<void> _save({bool saveAndNew = false}) async {
    if (nameCtrl.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(widget.isGroup ? 'Please enter Group Name.' : 'Please enter Item Name.')),
      );
      return;
    }
    setState(() => saving = true);
    final app = context.read<AppState>();
    final gross = double.tryParse(grossStockCtrl.text.trim()) ?? 0;
    final nett = nettStockCtrl.text.trim().isEmpty ? gross : (double.tryParse(nettStockCtrl.text.trim()) ?? gross);
    final body = {
      'name': nameCtrl.text.trim(),
      'is_group': widget.isGroup,
      'under_id': widget.isGroup ? 0 : (underId ?? 0),
      'price_currency1': double.tryParse(priceCtrl.text.trim()) ?? 0,
      'extra_charge_rate1': double.tryParse(extraRateCtrl.text.trim()) ?? 0,
      'unit_display_name': selectedUnit,
      'hsn_sac_code': hsnCtrl.text.trim(),
      'tax_rate': double.tryParse(taxRateCtrl.text.trim()) ?? 0,
      'gross_opening_stock': gross,
      'nett_opening_stock': nett,
      'remark': remarkCtrl.text.trim(),
    };
    final localRecord = Map<String, dynamic>.from(body)
      ..['gross_quantity'] = widget.item?['gross_quantity'] ?? gross
      ..['nett_quantity'] = widget.item?['nett_quantity'] ?? nett;

    await app.saveEntityLocalFirst(
      entity: 'item',
      existingId: widget.item?['id'],
      record: localRecord,
      pushPayload: body,
    );

    if (!mounted) return;
    if (saveAndNew && widget.item == null) {
      setState(() {
        saving = false;
        nameCtrl.clear();
        grossStockCtrl.clear();
        nettStockCtrl.clear();
        priceCtrl.clear();
        extraRateCtrl.clear();
        remarkCtrl.clear();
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
    final showExtra = app.isFeatureEnabled('ShowExtraChargeRate', fallback: true);
    final companyName = (app.activeCompany?['name'] ?? '').toString();

    return Scaffold(
      backgroundColor: AppTheme.formBackground,
      appBar: LegacyAppBar(
        title: companyName.isNotEmpty ? companyName : (widget.isGroup ? 'Stock Group' : 'Item'),
        subtitle: widget.item == null
            ? (widget.isGroup ? 'Add Item Group' : 'Add Item')
            : (widget.isGroup ? 'Edit Item Group' : 'Edit Item'),
        actions: [
          IconButton(
            tooltip: 'Save',
            icon: Image.asset('assets/icons/save_button_white.png',
                color: Colors.black, width: 22, height: 22, errorBuilder: (_, __, ___) => const Icon(Icons.save, color: Colors.black)),
            onPressed: saving ? null : () => _save(),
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
            // Card 1: Item Name* (left) + Unit* (right) matching live screenshot
            LegacyFormCard(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    flex: 65,
                    child: TextField(
                      controller: nameCtrl,
                      textCapitalization: TextCapitalization.words,
                      decoration: const InputDecoration(labelText: 'Item Name*', labelStyle: TextStyle(color: AppTheme.primaryDark)),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    flex: 35,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          children: [
                            const Text('Unit', style: TextStyle(fontWeight: FontWeight.bold, color: AppTheme.primaryDark, fontSize: 13)),
                            const SizedBox(width: 2),
                            Image.asset('assets/icons/star.png', width: 8, height: 8, errorBuilder: (_, __, ___) => const Text('*', style: TextStyle(color: Colors.red))),
                          ],
                        ),
                        DropdownButton<String>(
                          isExpanded: true,
                          value: unitOptions.contains(selectedUnit) ? selectedUnit : unitOptions.first,
                          items: unitOptions.map((u) => DropdownMenuItem(value: u, child: Text(u))).toList(),
                          onChanged: (v) => setState(() => selectedUnit = v ?? unitOptions.first),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            // Card 2: Rate* (left) + Currency* (right)
            LegacyFormCard(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    flex: 65,
                    child: TextField(
                      controller: priceCtrl,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      decoration: const InputDecoration(labelText: 'Rate*'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    flex: 35,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          children: [
                            const Text('Currency', style: TextStyle(fontWeight: FontWeight.bold, color: AppTheme.primaryDark, fontSize: 13)),
                            const SizedBox(width: 2),
                            Image.asset('assets/icons/star.png', width: 8, height: 8, errorBuilder: (_, __, ___) => const Text('*', style: TextStyle(color: Colors.red))),
                          ],
                        ),
                        DropdownButton<String>(
                          isExpanded: true,
                          value: currencyOptions.contains(selectedCurrency) ? selectedCurrency : currencyOptions.first,
                          items: currencyOptions.map((c) => DropdownMenuItem(value: c, child: Text(c))).toList(),
                          onChanged: (v) => setState(() => selectedCurrency = v ?? currencyOptions.first),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            // Card 3: ExtraCharge Rate (left) + Currency (right)
            if (showExtra)
              LegacyFormCard(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Expanded(
                      flex: 65,
                      child: TextField(
                        controller: extraRateCtrl,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        decoration: const InputDecoration(labelText: 'ExtraCharge Rate'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      flex: 35,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Text('Currency', style: TextStyle(fontWeight: FontWeight.bold, color: AppTheme.primaryDark, fontSize: 13)),
                          DropdownButton<String>(
                            isExpanded: true,
                            value: currencyOptions.contains(selectedExtraCurrency) ? selectedExtraCurrency : currencyOptions.first,
                            items: currencyOptions.map((c) => DropdownMenuItem(value: c, child: Text(c))).toList(),
                            onChanged: (v) => setState(() => selectedExtraCurrency = v ?? currencyOptions.first),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

            // Card 4: Gross Quantity (left) + Nett Quantity (right)
            LegacyFormCard(
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: grossStockCtrl,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      onChanged: (v) {
                        if (nettStockCtrl.text.isEmpty || widget.item == null) {
                          nettStockCtrl.text = v;
                        }
                      },
                      decoration: const InputDecoration(labelText: 'Gross Quantity'),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: TextField(
                      controller: nettStockCtrl,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      decoration: const InputDecoration(labelText: 'Nett Quantity'),
                    ),
                  ),
                ],
              ),
            ),

            // Card 5: Remark (+ Stock Group & GST when applicable)
            LegacyFormCard(
              child: Column(
                children: [
                  TextField(
                    controller: remarkCtrl,
                    maxLines: 3,
                    maxLength: 150,
                    decoration: const InputDecoration(labelText: 'Remark', alignLabelWithHint: true),
                  ),
                  if (groups.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    DropdownButtonFormField<int>(
                      value: groups.any((g) => toIntOrNull(g['id']) == underId) ? underId : null,
                      decoration: const InputDecoration(labelText: 'Stock Group'),
                      items: [
                        const DropdownMenuItem<int>(value: null, child: Text('No Group')),
                        ...groups.map((g) => DropdownMenuItem<int>(value: toInt(g['id']), child: Text(g['name'].toString()))),
                      ],
                      onChanged: (v) => setState(() => underId = v),
                    ),
                  ],
                  if (enableGst) ...[
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(child: TextField(controller: hsnCtrl, decoration: const InputDecoration(labelText: 'HSN / SAC Code'))),
                        const SizedBox(width: 10),
                        Expanded(
                          child: TextField(
                            controller: taxRateCtrl,
                            keyboardType: const TextInputType.numberWithOptions(decimal: true),
                            decoration: const InputDecoration(labelText: 'Tax Rate (%)'),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ],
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

  void _addUnitDialog([Map<String, dynamic>? existing]) {
    final nameCtrl = TextEditingController(text: existing?['name']?.toString() ?? '');
    final shortCtrl = TextEditingController(text: existing?['short_name']?.toString() ?? '');
    final precCtrl = TextEditingController(text: (existing?['unit_precision'] ?? 3).toString());
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(existing == null ? 'Add Unit' : 'Edit Unit'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Unit Name (e.g. Gram)')),
            const SizedBox(height: 8),
            TextField(controller: shortCtrl, decoration: const InputDecoration(labelText: 'Short Name (e.g. gm)')),
            const SizedBox(height: 8),
            TextField(controller: precCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Decimal Precision (0-6)')),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('CANCEL')),
          ElevatedButton(
            onPressed: () async {
              final body = {
                'name': nameCtrl.text.trim(),
                'short_name': shortCtrl.text.trim(),
                'unit_precision': int.tryParse(precCtrl.text) ?? 3,
              };
              await context.read<AppState>().saveEntityLocalFirst(
                entity: 'unit',
                existingId: toIntOrNull(existing?['id']),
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
      appBar: LegacyAppBar(title: (app.activeCompany?['name'] ?? '').toString(), subtitle: 'Unit List'),
      body: ListView.separated(
        itemCount: units.length,
        separatorBuilder: (_, __) => const Divider(height: 1),
        itemBuilder: (_, i) {
          final u = Map<String, dynamic>.from(units[i]);
          return ListTile(
            title: Text('${u['name']} (${u['short_name']})', style: const TextStyle(fontWeight: FontWeight.bold)),
            subtitle: Text('Precision: ${u['unit_precision']} decimals'),
            onTap: () => _addUnitDialog(u),
          );
        },
      ),
      floatingActionButton: LegacyFab(onPressed: () => _addUnitDialog()),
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
          final item = items.where((e) => toIntOrNull(e['id']) == toIntOrNull(p['item_id'])).firstOrNull ?? {'name': 'Item #${p['item_id']}'};
          return ListTile(
            title: Text(item['name'].toString()),
            subtitle: Text('Extra: ${p['extra_charge_rate1']}'),
            trailing: Text(app.formatAmount(p['price_currency1']), style: const TextStyle(fontWeight: FontWeight.bold)),
          );
        },
      ),
      floatingActionButton: LegacyFab(onPressed: _addPriceDialog),
    );
  }
}
