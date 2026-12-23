import 'package:flutter/material.dart';

/// Exact theme colors, typography & legacy UI building blocks matching the live
/// EasyAccount1.1 screenshots & XML resources (actionbar_taansparent #330987A6,
/// dashboard_menu_background #0987A6, #DCDCDC forms, white bordered cards).
class AppTheme {
  static const Color primary = Color(0xFFB8DDD8);
  static const Color primaryDark = Color(0xFF0987A6);
  static const Color colorAccent = Color(0xFF0987A6);
  static const Color appthemePrimary = Color(0xFF009688);
  static const Color appthemePrimaryDark = Color(0xFF00796B);
  static const Color dashboardMenuBg = Color(0xFF0987A6);
  static const Color actionBarBg = Color(0xFFCCE6EC); // @color/actionbar_taansparent over white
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
      fontFamily: 'Roboto',
      primaryColor: primaryDark,
      colorScheme: const ColorScheme.light(
        primary: primaryDark,
        secondary: appthemePrimary,
        surface: Colors.white,
      ),
      scaffoldBackgroundColor: Colors.white,
      appBarTheme: const AppBarTheme(
        backgroundColor: actionBarBg,
        foregroundColor: Colors.black,
        elevation: 1,
        iconTheme: IconThemeData(color: Colors.black),
        titleTextStyle: TextStyle(
          fontSize: 19,
          fontWeight: FontWeight.w500,
          color: Colors.black,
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
          textStyle: const TextStyle(fontWeight: FontWeight.bold),
        ),
      ),
      inputDecorationTheme: const InputDecorationTheme(
        border: UnderlineInputBorder(),
        focusedBorder: UnderlineInputBorder(borderSide: BorderSide(color: primaryDark, width: 2)),
        isDense: true,
        contentPadding: EdgeInsets.symmetric(horizontal: 4, vertical: 8),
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
                            fontSize: 44,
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

/// Exact toolbar_main.xml (@color/actionbar_taansparent light cyan bar with black text/icons)
/// Pass darkTheme: true for teal (#0987A6) header screens where white text/icons are used.
class LegacyAppBar extends StatelessWidget implements PreferredSizeWidget {
  final String title;
  final String? subtitle;
  final List<Widget>? actions;
  final Widget? leading;
  final bool darkTheme;

  const LegacyAppBar({
    super.key,
    required this.title,
    this.subtitle,
    this.actions,
    this.leading,
    this.darkTheme = false,
  });

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);

  @override
  Widget build(BuildContext context) {
    final bg = darkTheme ? AppTheme.primaryDark : AppTheme.actionBarBg;
    final fg = darkTheme ? Colors.white : Colors.black;
    final subFg = darkTheme ? Colors.white70 : Colors.black54;

    return AppBar(
      backgroundColor: bg,
      foregroundColor: fg,
      elevation: 1,
      iconTheme: IconThemeData(color: fg),
      leading: leading,
      automaticallyImplyLeading: false,
      titleSpacing: 8,
      title: Row(
        children: [
          Image.asset(
            'assets/icons/icon4.png',
            width: 34,
            height: 34,
            errorBuilder: (_, __, ___) => Icon(Icons.account_balance, color: fg),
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
                  style: TextStyle(fontSize: 19, fontWeight: FontWeight.w500, color: fg),
                ),
                if (subtitle != null && subtitle!.isNotEmpty)
                  Text(
                    subtitle!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 13, color: subFg),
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

/// Exact legacy screenshot balance formatter:
/// + Rs 194178 (green), - Rs 41534 (red), Nil (black)
class LegacyBalance {
  static String formatSigned(double val, String symbol, {int decimals = 3}) {
    if (val.abs() < 0.0001) return 'Nil';
    final sign = val < 0 ? '-' : '+';
    final absVal = val.abs();
    final isWhole = (absVal - absVal.roundToDouble()).abs() < 0.0001;
    final numStr = isWhole ? absVal.round().toString() : absVal.toStringAsFixed(decimals);
    return '$sign $symbol $numStr';
  }

  static Color colorFor(double val) {
    if (val.abs() < 0.0001) return Colors.black;
    return val < 0 ? AppTheme.debitRed : AppTheme.creditGreen;
  }
}
