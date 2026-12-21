import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/state/app_state.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/safe_cast.dart';

class BoxesScreen extends StatefulWidget {
  const BoxesScreen({super.key});

  @override
  State<BoxesScreen> createState() => _BoxesScreenState();
}

class _BoxesScreenState extends State<BoxesScreen> {
  List<dynamic> boxes = [];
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
    final list = await app.local.getEntities(cid, 'box');
    if (mounted) setState(() => boxes = list);
  }

  void _openDialog([Map<String, dynamic>? b]) {
    final nameCtrl = TextEditingController(text: (b?['box_name'] ?? '').toString());
    final wtCtrl = TextEditingController(text: (b?['gross_wt'] ?? 0).toString());
    final detailsCtrl = TextEditingController(text: (b?['details'] ?? '').toString());
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(b == null ? 'Add Box' : 'Edit Box'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Box Name *')),
            const SizedBox(height: 8),
            TextField(controller: wtCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Gross Weight')),
            const SizedBox(height: 8),
            TextField(controller: detailsCtrl, decoration: const InputDecoration(labelText: 'Details')),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('CANCEL')),
          ElevatedButton(
            onPressed: () async {
              if (nameCtrl.text.trim().isEmpty) {
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Please enter Box Name.')));
                return;
              }
              final body = {
                'box_name': nameCtrl.text.trim(),
                'gross_wt': double.tryParse(wtCtrl.text) ?? 0,
                'details': detailsCtrl.text.trim(),
              };
              await context.read<AppState>().saveEntityLocalFirst(
                entity: 'box',
                existingId: toIntOrNull(b?['id']),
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
    final totalWt = boxes.fold<double>(0, (s, e) => s + toDouble(e['gross_wt']));
    return Scaffold(
      appBar: const LegacyAppBar(title: 'Box Details'),
      body: Column(
        children: [
          Container(
            width: double.infinity,
            color: AppTheme.tableHeader,
            padding: const EdgeInsets.all(10),
            child: Text('Total Gross Weight: ${totalWt.toStringAsFixed(3)}', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
          ),
          Expanded(
            child: ListView.separated(
              itemCount: boxes.length,
              separatorBuilder: (_, __) => const Divider(height: 1),
              itemBuilder: (_, i) {
                final b = Map<String, dynamic>.from(boxes[i]);
                return ListTile(
                  title: Text(b['box_name'].toString(), style: const TextStyle(fontWeight: FontWeight.bold)),
                  subtitle: Text(b['details']?.toString() ?? ''),
                  trailing: Text('${b['gross_wt']} gm', style: const TextStyle(fontWeight: FontWeight.bold, color: AppTheme.primaryDark)),
                  onTap: () => _openDialog(b),
                  onLongPress: () async {
                    await context.read<AppState>().deleteEntityLocalFirst(entity: 'box', id: toInt(b['id']));
                    _loadLocal();
                  },
                );
              },
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(onPressed: () => _openDialog(), child: const Icon(Icons.add)),
    );
  }
}
