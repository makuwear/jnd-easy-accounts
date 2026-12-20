import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/state/app_state.dart';
import '../../core/theme/app_theme.dart';

class CurrencyPickerScreen extends StatefulWidget {
  const CurrencyPickerScreen({super.key});

  @override
  State<CurrencyPickerScreen> createState() => _CurrencyPickerScreenState();
}

class _CurrencyPickerScreenState extends State<CurrencyPickerScreen> {
  List<dynamic> currencies = [];
  bool loading = true;
  String search = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => loading = true);
    final res = await context.read<AppState>().api.get('/currencies', query: {'search': search});
    if (mounted) {
      setState(() {
        currencies = List<dynamic>.from(res['currencies'] ?? []);
        loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const LegacyAppBar(title: 'Currency Master', subtitle: 'All Countries & Symbols'),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(8),
            child: TextField(
              decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'Search country, code (INR/USD/AED)...'),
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
                    itemCount: currencies.length,
                    separatorBuilder: (_, __) => const Divider(height: 1),
                    itemBuilder: (_, i) {
                      final c = Map<String, dynamic>.from(currencies[i]);
                      return ListTile(
                        leading: CircleAvatar(
                          backgroundColor: AppTheme.primaryDark,
                          child: Text(c['symbol'].toString(), style: const TextStyle(color: Colors.white, fontSize: 12)),
                        ),
                        title: Text('${c['code']} — ${c['name']}', style: const TextStyle(fontWeight: FontWeight.bold)),
                        subtitle: Text('${c['country'] ?? ''} • Decimals: ${c['decimal_precision']}'),
                        onTap: () => Navigator.pop(context, c),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
