import 'package:flutter/material.dart';

/// Exact theme colors & monospace typography extracted from legacy
/// EasyAccount1.1/res/values/color.xml, styles.xml, and easyaccounttheme.xml
class AppTheme {
  static const Color primary = Color(0xFFB8DDD8);
  static const Color primaryDark = Color(0xFF0987A6);
  static const Color colorAccent = Color(0xFF0987A6);
  static const Color appthemePrimary = Color(0xFF009688);
  static const Color appthemePrimaryDark = Color(0xFF00796B);
  static const Color dashboardMenuBg = Color(0xFF0987A6);
  static const Color actionBarTransparent = Color(0x330987A6);
  static const Color tableHeader = Color(0xFF01827B);
  static const Color cellBorder = Color(0xFF1B3280);
  static const Color whiteSmoke = Color(0xFFEBF4FA);
  static const Color fabAmber = Color(0xFFFFB805);
  static const Color debitRed = Color(0xFFFF0000);
  static const Color creditGreen = Color(0xFF008000);
  static const Color gold = Color(0xFFE6B121);
  static const Color listSelector = Color(0xFFFFFF00);

  static ThemeData build() {
    return ThemeData(
      useMaterial3: false,
      fontFamily: 'monospace',
      primaryColor: primaryDark,
      colorScheme: const ColorScheme.light(
        primary: primaryDark,
        secondary: appthemePrimary,
        surface: Colors.white,
      ),
      scaffoldBackgroundColor: Colors.white,
      appBarTheme: const AppBarTheme(
        backgroundColor: primaryDark,
        foregroundColor: Colors.white,
        elevation: 2,
        titleTextStyle: TextStyle(
          fontFamily: 'monospace',
          fontSize: 19,
          fontWeight: FontWeight.bold,
          color: Colors.white,
        ),
      ),
      floatingActionButtonTheme: const FloatingActionButtonThemeData(
        backgroundColor: primaryDark,
        foregroundColor: Colors.white,
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: primaryDark,
          foregroundColor: Colors.white,
          textStyle: const TextStyle(
            fontFamily: 'monospace',
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
      inputDecorationTheme: const InputDecorationTheme(
        border: OutlineInputBorder(),
        isDense: true,
        contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      ),
    );
  }
}

class LegacyAppBar extends StatelessWidget implements PreferredSizeWidget {
  final String title;
  final String? subtitle;
  final List<Widget>? actions;
  final Widget? leading;

  const LegacyAppBar({
    super.key,
    required this.title,
    this.subtitle,
    this.actions,
    this.leading,
  });

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);

  @override
  Widget build(BuildContext context) {
    return AppBar(
      backgroundColor: AppTheme.primaryDark,
      leading: leading,
      titleSpacing: 8,
      title: Row(
        children: [
          Image.asset(
            'assets/icons/icon4.png',
            width: 28,
            height: 28,
            errorBuilder: (_, __, ___) => const Icon(Icons.account_balance, color: Colors.white),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.white),
                ),
                if (subtitle != null && subtitle!.isNotEmpty)
                  Text(
                    subtitle!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 12, color: Colors.white70),
                  ),
              ],
            ),
          ),
        ],
      ),
      actions: actions,
    );
  }
}
