import 'package:flutter/material.dart';

/// Exact theme colors, typography & legacy UI building blocks from
/// EasyAccount1.1/res/values/color.xml, arrays.xml, styles.xml, and layout XMLs.
class AppTheme {
  static const Color primary = Color(0xFFB8DDD8);
  static const Color primaryDark = Color(0xFF0987A6);
  static const Color colorAccent = Color(0xFF0987A6);
  static const Color appthemePrimary = Color(0xFF009688);
  static const Color appthemePrimaryDark = Color(0xFF00796B);
  static const Color dashboardMenuBg = Color(0xFF0987A6);
  static const Color actionBarTransparent = Color(0x330987A6);
  static const Color tabWidgetTeal = Color(0xFF0097A7);
  static const Color fabMenuBlue = Color(0xFF1EAAC2);
  static const Color tableHeader = Color(0xFF01827B);
  static const Color cellBorder = Color(0xFF1B3280);
  static const Color whiteSmoke = Color(0xFFEBF4FA);
  static const Color formBackground = Color(0xFFDCDCDC);
  static const Color cardBorder = Color(0xFFC4C4C4);
  static const Color fabAmber = Color(0xFFFFB805);
  static const Color debitRed = Color(0xFFFF0000);
  static const Color creditGreen = Color(0xFF008000);
  static const Color gold = Color(0xFFE6B121);
  static const Color listSelector = Color(0xFFFFFF00);

  /// Exact @array/States from EasyAccount1.1/res/values/arrays.xml
  static const List<String> indianStates = [
    '-Select State-',
    'Andhra Pradesh',
    'Arunachal Pradesh',
    'Bihar',
    'Goa',
    'Gujarat',
    'Haryana',
    'Himachal Pradesh',
    'Jammu and Kashmir',
    'Karnataka',
    'Kerala',
    'Madhya Pradesh',
    'Maharashtra',
    'Manipur',
    'Meghalaya',
    'Mizoram',
    'Nagaland',
    'Orissa',
    'Punjab',
    'Rajasthan',
    'Sikkim',
    'Tamil Nadu',
    'Tripura',
    'Uttar Pradesh',
    'West Bengal',
    'Chhattisgarh',
    'Uttarakhand',
    'Jharkhand',
    'Telangana',
  ];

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
          fontSize: 18,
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
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(3)),
          textStyle: const TextStyle(
            fontFamily: 'monospace',
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
      inputDecorationTheme: const InputDecorationTheme(
        border: UnderlineInputBorder(),
        focusedBorder: UnderlineInputBorder(borderSide: BorderSide(color: primaryDark, width: 2)),
        isDense: true,
        contentPadding: EdgeInsets.symmetric(horizontal: 6, vertical: 8),
      ),
    );
  }
}

/// Exact @drawable/custobackground white card inside #DCDCDC ScrollView
class LegacyFormCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry margin;
  final EdgeInsetsGeometry padding;

  const LegacyFormCard({
    super.key,
    required this.child,
    this.margin = const EdgeInsets.symmetric(horizontal: 6, vertical: 5),
    this.padding = const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      margin: margin,
      padding: padding,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: AppTheme.cardBorder, width: 1),
      ),
      child: child,
    );
  }
}

/// Exact @layout/customizeddashboardtabs rectangular #0987a6 tile
class LegacyDashboardTile extends StatelessWidget {
  final String title;
  final String iconAsset;
  final IconData fallbackIcon;
  final String? countText;
  final Widget? topLeftBadge;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;

  const LegacyDashboardTile({
    super.key,
    required this.title,
    required this.iconAsset,
    required this.fallbackIcon,
    this.countText,
    this.topLeftBadge,
    required this.onTap,
    this.onLongPress,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppTheme.dashboardMenuBg,
      elevation: 2,
      child: InkWell(
        onTap: onTap,
        onLongPress: onLongPress,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(10, 6, 10, 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: topLeftBadge ??
                        Text(
                          countText ?? '',
                          maxLines: 1,
                          overflow: TextOverflow.clip,
                          style: TextStyle(
                            fontSize: 42,
                            height: 1.05,
                            fontWeight: FontWeight.normal,
                            color: countText != null ? Colors.white : Colors.transparent,
                          ),
                        ),
                  ),
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Image.asset(
                      iconAsset,
                      width: 38,
                      height: 40,
                      fit: BoxFit.contain,
                      errorBuilder: (_, __, ___) => Icon(fallbackIcon, color: Colors.white, size: 36),
                    ),
                  ),
                ],
              ),
              Text(
                title.toUpperCase(),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Legacy rounded floating action button using @drawable/plus
class LegacyFab extends StatelessWidget {
  final VoidCallback onPressed;
  final String? tooltip;

  const LegacyFab({super.key, required this.onPressed, this.tooltip});

  @override
  Widget build(BuildContext context) {
    return FloatingActionButton(
      tooltip: tooltip,
      backgroundColor: AppTheme.primaryDark,
      elevation: 8,
      onPressed: onPressed,
      child: Image.asset(
        'assets/icons/plus.png',
        width: 24,
        height: 24,
        color: Colors.white,
        errorBuilder: (_, __, ___) => const Icon(Icons.add, color: Colors.white),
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
                  style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: Colors.white),
                ),
                if (subtitle != null && subtitle!.isNotEmpty)
                  Text(
                    subtitle!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 11.5, color: Colors.white70),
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

/// Exact legacy Dr/Cr & multi-currency balance string formatter matching UIHelperClass
class LegacyBalance {
  static String formatSigned(double val, String symbol, {int decimals = 2}) {
    if (val.abs() < 0.0001) return 'Nil';
    final tag = val < 0 ? 'Dr' : 'Cr';
    return '$symbol ${val.abs().toStringAsFixed(decimals)} $tag';
  }

  static Color colorFor(double val) {
    if (val.abs() < 0.0001) return Colors.black;
    return val < 0 ? AppTheme.debitRed : AppTheme.creditGreen;
  }
}
