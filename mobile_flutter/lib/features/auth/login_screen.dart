import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/state/app_state.dart';
import '../../core/theme/app_theme.dart';
import '../companies/company_dashboard_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  bool isRegister = false;
  bool loading = false;
  String? error;
  final nameCtrl = TextEditingController();
  final emailCtrl = TextEditingController();
  final phoneCtrl = TextEditingController();
  final passCtrl = TextEditingController();

  Future<void> _submit() async {
    if (emailCtrl.text.trim().isEmpty || passCtrl.text.isEmpty || (isRegister && nameCtrl.text.trim().isEmpty)) {
      setState(() => error = 'Please fill in all required fields.');
      return;
    }
    setState(() {
      loading = true;
      error = null;
    });
    final app = context.read<AppState>();
    try {
      if (isRegister) {
        await app.register(nameCtrl.text, emailCtrl.text, phoneCtrl.text, passCtrl.text);
      } else {
        await app.login(emailCtrl.text, passCtrl.text);
      }
      if (!mounted) return;
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => const CompanyDashboardScreen()),
      );
    } catch (e) {
      setState(() => error = e.toString());
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  void _showServerDialog() {
    final app = context.read<AppState>();
    final ctrl = TextEditingController(text: app.api.baseUrl);
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Cloud API Server URL'),
        content: TextField(
          controller: ctrl,
          decoration: const InputDecoration(
            labelText: 'Base API URL',
            hintText: 'https://jnd-easy-accounts-api.onrender.com/api/v1',
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('CANCEL')),
          ElevatedButton(
            onPressed: () async {
              await app.setApiUrl(ctrl.text);
              if (mounted) Navigator.pop(context);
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
      appBar: LegacyAppBar(
        title: 'Eazy Accounts',
        subtitle: isRegister ? 'Create Cloud Account' : 'Cloud Login',
        actions: [
          IconButton(
            icon: const Icon(Icons.cloud_outlined),
            tooltip: 'Cloud Server URL',
            onPressed: _showServerDialog,
          ),
        ],
      ),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Card(
            elevation: 4,
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Image.asset(
                    'assets/icons/icon1.png',
                    width: 68,
                    height: 68,
                    errorBuilder: (_, __, ___) => const Icon(Icons.account_balance_wallet, size: 60, color: AppTheme.primaryDark),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    isRegister ? 'REGISTER CLOUD ACCOUNT' : 'EAZY ACCOUNTS LOGIN',
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: AppTheme.primaryDark,
                    ),
                  ),
                  const SizedBox(height: 16),
                  if (error != null)
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(8),
                      margin: const EdgeInsets.only(bottom: 12),
                      color: Colors.red.shade50,
                      child: Text(error!, style: const TextStyle(color: Colors.red)),
                    ),
                  if (isRegister) ...[
                    TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Full Name')),
                    const SizedBox(height: 10),
                    TextField(controller: phoneCtrl, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'Mobile Number')),
                    const SizedBox(height: 10),
                  ],
                  TextField(
                    controller: emailCtrl,
                    keyboardType: TextInputType.emailAddress,
                    decoration: const InputDecoration(labelText: 'Email'),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: passCtrl,
                    obscureText: true,
                    decoration: const InputDecoration(labelText: 'Password'),
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    height: 44,
                    child: ElevatedButton(
                      onPressed: loading ? null : _submit,
                      child: loading
                          ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                          : Text(isRegister ? 'CREATE ACCOUNT' : 'LOGIN'),
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextButton(
                    onPressed: () => setState(() {
                      isRegister = !isRegister;
                      error = null;
                    }),
                    child: Text(isRegister ? 'Already have an account? Login' : 'New user? Register Cloud Account'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
