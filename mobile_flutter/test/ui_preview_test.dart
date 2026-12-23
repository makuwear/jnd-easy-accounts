import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:jnd_eazy_accounts/core/local/local_db.dart';
import 'package:jnd_eazy_accounts/core/state/app_state.dart';
import 'package:jnd_eazy_accounts/core/theme/app_theme.dart';
import 'package:jnd_eazy_accounts/features/accounts/accounts_screens.dart';
import 'package:jnd_eazy_accounts/features/company_home/company_home_screen.dart';
import 'package:jnd_eazy_accounts/features/stock/stock_screens.dart';
import 'package:jnd_eazy_accounts/features/vouchers/vouchers_screens.dart';

Future<void> _saveShot(WidgetTester tester, GlobalKey boundaryKey, String outPath) async {
  await tester.pumpAndSettle();
  await tester.runAsync(() async {
    final boundary = boundaryKey.currentContext!.findRenderObject() as RenderRepaintBoundary;
    final img = await boundary.toImage(pixelRatio: 2.0);
    final byteData = await img.toByteData(format: ui.ImageByteFormat.png);
    final file = File(outPath);
    await file.parent.create(recursive: true);
    await file.writeAsBytes(byteData!.buffer.asUint8List());
  });
}

void main() {
  testWidgets('Render APK UI screenshots matching legacy EasyAccount1.1', (tester) async {
    if (!Platform.isWindows) return;
    debugDisableShadows = false;
    addTearDown(() => debugDisableShadows = true);
    await tester.runAsync(() async {
      Future<void> loadFont(String family, List<String> paths) async {
        final loader = FontLoader(family);
        for (final path in paths) {
          final f = File(path);
          if (await f.exists()) {
            final bytes = await f.readAsBytes();
            loader.addFont(Future.value(ByteData.view(bytes.buffer)));
          }
        }
        await loader.load();
      }
      const sdkFonts = r'C:\Users\ACER\DevTools\flutter\bin\cache\artifacts\material_fonts';
      await loadFont('monospace', [r'C:\Windows\Fonts\consola.ttf', r'C:\Windows\Fonts\consolab.ttf']);
      await loadFont('Roboto', ['$sdkFonts\\roboto-regular.ttf', '$sdkFonts\\roboto-bold.ttf']);
      await loadFont('MaterialIcons', ['$sdkFonts\\materialicons-regular.otf']);
    });

    LocalDb.useMemoryForTest = true;
    const outDir = r'C:\Users\ACER\.gemini\antigravity\brain\37d759a4-4814-4095-87e0-edd3d5311dce\ui_previews';

    tester.view.physicalSize = const Size(824, 1784);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final app = AppState();
    app.api.companyId = 1;
    app.activeCompany = {
      'id': 1,
      'name': 'Shree Jewellers',
      'currency_code': 'INR',
      'currency_symbol': '₹',
      'decimal_precision': 2,
    };
    app.companyConfig = {
      'EnableGST': 'Yes',
      'ShowExtraChargeRate': 'Yes',
      'ShowBhavInVoucher': 'Yes',
      'AllowMultiCurrency': 'No',
      'PartyWicePriceList': 'Yes',
      'SC1': 'Rs',
    };
    app.syncStatusText = 'Synced (Cloud)';

    await app.local.replaceEntities(1, 'ledger', [
      {'id': 1, 'name': 'Default', 'is_group': true, 'is_system': true, 'under_id': 0},
      {'id': 2, 'name': 'Sundry Debtors', 'is_group': true, 'is_system': false, 'under_id': 0},
      {'id': 10, 'name': 'Rajesh Bullion', 'is_group': false, 'is_system': false, 'under_id': 2, 'current_balance_currency1': -45250.0, 'primary_mobile_no': '9876543210', 'city': 'Mumbai', 'state': 'Maharashtra'},
      {'id': 11, 'name': 'Cash', 'is_group': false, 'is_system': true, 'under_id': 1, 'current_balance_currency1': 12000.0},
      {'id': 12, 'name': 'Sales', 'is_group': false, 'is_system': true, 'under_id': 1, 'current_balance_currency1': 0.0},
    ]);
    await app.local.replaceEntities(1, 'unit', [
      {'id': 1, 'name': 'Gram', 'short_name': 'gm', 'unit_precision': 3},
      {'id': 2, 'name': 'Piece', 'short_name': 'pcs', 'unit_precision': 0},
    ]);
    await app.local.replaceEntities(1, 'item', [
      {'id': 1, 'name': 'Gold 22K', 'is_group': true, 'under_id': 0},
      {'id': 100, 'name': 'Gold Chain 22K', 'is_group': false, 'under_id': 1, 'price_currency1': 7250.0, 'extra_charge_rate1': 450.0, 'unit_display_name': 'gm', 'hsn_sac_code': '71131910', 'tax_rate': 3.0, 'gross_quantity': 125.5, 'nett_quantity': 122.0, 'gross_opening_stock': 125.5, 'nett_opening_stock': 122.0},
    ]);
    await app.local.replaceEntities(1, 'voucher', [
      {
        'id': 501,
        'type': 'Sales',
        'voucher_number': 'SAL-0001',
        'voucher_date': '2026-12-23T10:30:00',
        'party_ledger_id': 10,
        'party_ledger': {'id': 10, 'name': 'Rajesh Bullion'},
        'amount_currency1': 77000.0,
        'is_freeze': false,
        'items': [{'item_id': 100, 'item_name': 'Gold Chain 22K', 'quantity': 10.0, 'less_quantity': 0.5, 'rate1': 7250.0, 'extra_charge_rate1': 450.0, 'total1': 77000.0, 'tax_rate': 3.0, 'is_return': false}],
        'attachments': [],
        'bhav_entries': [],
      },
    ]);

    Future<void> renderScreen(Widget screen, String filename, {Future<void> Function()? afterPump}) async {
      final key = GlobalKey();
      await tester.pumpWidget(
        ChangeNotifierProvider<AppState>.value(
          value: app,
          child: RepaintBoundary(
            key: key,
            child: MaterialApp(
              debugShowCheckedModeBanner: false,
              theme: AppTheme.build(),
              home: screen,
            ),
          ),
        ),
      );
      await tester.runAsync(() async {
        final ctx = key.currentContext!;
        for (final asset in const [
          'assets/icons/icon4.png',
          'assets/icons/plus.png',
          'assets/icons/save_button_white.png',
          'assets/icons/close_button_white.png',
          'assets/icons/bluetooth_print_button.png',
          'assets/icons/share_button_white.png',
          'assets/icons/qr_code_scan_icon.png',
          'assets/icons/up_arrow.png',
          'assets/icons/down_arrow.png',
          'assets/icons/new_account_grp_icon1.png',
          'assets/icons/new_vouchers_icon1.png',
          'assets/icons/new_stock_icon1.png',
          'assets/icons/new_report_icon1.png',
          'assets/icons/settings_icon_new.png',
          'assets/icons/shopping27.png',
          'assets/icons/delivery33.png',
          'assets/icons/bhavbook.png',
          'assets/icons/user2.png',
          'assets/icons/ic_action_refresh.png',
          'assets/icons/sale1.png',
          'assets/icons/purchase1.png',
          'assets/icons/receipt1.png',
          'assets/icons/payment1.png',
          'assets/icons/salereturn1.png',
          'assets/icons/purchasereturn1.png',
          'assets/icons/transferfilter1.png',
          'assets/icons/details_blue.png',
          'assets/icons/vouchers_icon_white.png',
          'assets/icons/price_list_icon_white.png',
          'assets/icons/star.png',
        ]) {
          try {
            await precacheImage(AssetImage(asset), ctx);
          } catch (_) {}
        }
      });
      await tester.pumpAndSettle();
      if (afterPump != null) {
        await afterPump();
        await tester.pumpAndSettle();
      }
      await _saveShot(tester, key, '$outDir\\$filename');
    }

    await renderScreen(const CompanyHomeScreen(), '01_company_home.png');
    await renderScreen(const AddEditItemScreen(isGroup: true), '02_create_stock_group.png');
    await renderScreen(const AddEditItemScreen(isGroup: false, initialGroupId: 1), '03_create_stock_item.png');

    // All Vouchers + Speed Dial expanded
    await renderScreen(const AllVouchersScreen(), '04_all_vouchers_speed_dial.png', afterPump: () async {
      await tester.tap(find.byType(FloatingActionButton).last);
    });

    // Create Sales Voucher (prefilled with sample party + amount + expanded Item Details)
    await renderScreen(
      AddEditVoucherScreen(
        initialType: 'Sales',
        existing: {
          'type': 'Sales',
          'voucher_date': '2026-12-23T10:30:00',
          'party_ledger_id': 10,
          'amount_currency1': 77000.0,
          'tax_mode': 'On Estimate',
          'cgst_amount': 1155.0,
          'sgst_amount': 1155.0,
          'items': [
            {'item_id': 100, 'item_name': 'Gold Chain 22K', 'quantity': 10.0, 'less_quantity': 0.5, 'rate1': 7250.0, 'extra_charge_rate1': 450.0, 'total1': 77000.0, 'tax_rate': 3.0, 'is_return': false},
          ],
        },
      ),
      '05_create_voucher.png',
    );

    // Tap "Add Item" inside Create Voucher to show AddItemView!
    final voucherKey = GlobalKey();
    await tester.pumpWidget(
      ChangeNotifierProvider<AppState>.value(
        value: app,
        child: RepaintBoundary(
          key: voucherKey,
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: AppTheme.build(),
            home: const AddEditVoucherScreen(initialType: 'Sales'),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add Item'));
    await _saveShot(tester, voucherKey, '$outDir\\06_add_voucher_item.png');

    await renderScreen(const AddEditLedgerScreen(isGroup: true), '07_create_account_group.png');
    await renderScreen(const AddEditLedgerScreen(isGroup: false, initialGroupId: 2), '08_create_account.png');
    await renderScreen(
      const AccountVoucherTabScreen(
        ledger: {'id': 10, 'name': 'Rajesh Bullion', 'current_balance_currency1': -45250.0, 'opening_balance_currency1': -10000.0, 'primary_mobile_no': '9876543210', 'city': 'Mumbai', 'state': 'Maharashtra', 'gstin_no': '27AAAPL1234C1Z1'},
      ),
      '09_account_tabs.png',
    );
  });
}
