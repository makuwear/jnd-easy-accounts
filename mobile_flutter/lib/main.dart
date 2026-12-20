import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'core/state/app_state.dart';
import 'core/theme/app_theme.dart';
import 'features/auth/login_screen.dart';
import 'features/companies/company_dashboard_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final appState = AppState();
  await appState.init();

  runApp(
    ChangeNotifierProvider.value(
      value: appState,
      child: const EazyAccountsApp(),
    ),
  );
}

class EazyAccountsApp extends StatefulWidget {
  const EazyAccountsApp({super.key});

  @override
  State<EazyAccountsApp> createState() => _EazyAccountsAppState();
}

class _EazyAccountsAppState extends State<EazyAccountsApp> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    context.read<AppState>().onAppLifecycleChanged(state);
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    return MaterialApp(
      title: 'Eazy Accounts',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.build(),
      home: app.user == null ? const LoginScreen() : const CompanyDashboardScreen(),
    );
  }
}
