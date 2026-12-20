import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/state/app_state.dart';
import '../../core/theme/app_theme.dart';

class PaymentSubscriptionScreen extends StatefulWidget {
  const PaymentSubscriptionScreen({super.key});

  @override
  State<PaymentSubscriptionScreen> createState() => _PaymentSubscriptionScreenState();
}

class _PaymentSubscriptionScreenState extends State<PaymentSubscriptionScreen> {
  List<dynamic> transactions = [];
  bool loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  String? error;

  Future<void> _load() async {
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final res = await context.read<AppState>().api.get('/payments/transactions');
      if (mounted) {
        setState(() {
          transactions = List<dynamic>.from(res['transactions'] ?? []);
          loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          error = e.toString();
          loading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    return Scaffold(
      appBar: const LegacyAppBar(title: 'Subscription & Payments'),
      body: Column(
        children: [
          Card(
            margin: const EdgeInsets.all(10),
            color: AppTheme.whiteSmoke,
            child: ListTile(
              leading: const Icon(Icons.verified, color: AppTheme.creditGreen, size: 32),
              title: Text('Plan: ${app.user?['subscription_plan'] ?? 'free_unlimited'}', style: const TextStyle(fontWeight: FontWeight.bold)),
              subtitle: const Text('Cloud Sync + Neon DB + Google Drive Active'),
            ),
          ),
          Expanded(
            child: loading
                ? const Center(child: CircularProgressIndicator())
                : error != null
                    ? Center(child: Text(error!, style: const TextStyle(color: Colors.red)))
                    : transactions.isEmpty
                    ? const Center(child: Text('No payment transactions yet.'))
                    : ListView.separated(
                        itemCount: transactions.length,
                        separatorBuilder: (_, __) => const Divider(height: 1),
                        itemBuilder: (_, i) {
                          final t = Map<String, dynamic>.from(transactions[i]);
                          return ListTile(
                            title: Text('${t['currency']} ${t['amount']} (${t['status']})'),
                            subtitle: Text('Order: ${t['gateway_order_id'] ?? '-'}'),
                            trailing: Text(app.formatDate(t['created_at'])),
                          );
                        },
                      ),
          ),
        ],
      ),
    );
  }
}
