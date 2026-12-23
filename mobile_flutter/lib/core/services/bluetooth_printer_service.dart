import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../utils/safe_cast.dart';

/// Classic Bluetooth SPP (RFCOMM) thermal receipt printer service matching
/// legacy EasyAccount1.1 Bluetooth.java & DeviceListActivity.java
class BluetoothPrinterService {
  static const _channel = MethodChannel('jnd.easyaccounts/bluetooth_printer');
  static const _prefAddr = 'bt_printer_address';
  static const _prefName = 'bt_printer_name';

  static Future<Map<String, dynamic>> getStatus() async {
    try {
      final res = await _channel.invokeMethod('status');
      return Map<String, dynamic>.from(res as Map);
    } catch (_) {
      return {'available': false, 'enabled': false, 'connected': false};
    }
  }

  static Future<bool> isConnected() async {
    final s = await getStatus();
    return s['connected'] == true;
  }

  static Future<void> requestEnable() async {
    try {
      await _channel.invokeMethod('requestEnable');
    } catch (_) {}
  }

  static Future<List<Map<String, String>>> getPairedDevices() async {
    final res = await _channel.invokeMethod('getPairedDevices');
    return (res as List? ?? []).map((e) => Map<String, String>.from(e as Map)).toList();
  }

  static Future<List<Map<String, String>>> scanDevices() async {
    final res = await _channel.invokeMethod('scanDevices');
    return (res as List? ?? []).map((e) => Map<String, String>.from(e as Map)).toList();
  }

  static Future<bool> connect(String address, String name) async {
    final ok = await _channel.invokeMethod('connect', {'address': address, 'name': name});
    if (ok == true) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_prefAddr, address);
      await prefs.setString(_prefName, name);
    }
    return ok == true;
  }

  static Future<void> disconnect() async {
    try {
      await _channel.invokeMethod('disconnect');
    } catch (_) {}
  }

  static Future<bool> autoReconnectSaved() async {
    final prefs = await SharedPreferences.getInstance();
    final addr = prefs.getString(_prefAddr);
    final name = prefs.getString(_prefName) ?? 'Printer';
    if (addr == null || addr.isEmpty) return false;
    try {
      return await connect(addr, name);
    } catch (_) {
      return false;
    }
  }

  static Future<void> printEscPos(Uint8List bytes) async {
    await _channel.invokeMethod('printBytes', {'bytes': bytes});
  }

  /// Generates ESC/POS 58mm/80mm thermal receipt matching legacy EasyAccount print format
  static Uint8List buildVoucherReceiptBytes({
    required AppState app,
    required String voucherType,
    required String partyName,
    required DateTime date,
    required List<Map<String, dynamic>> items,
    required List<Map<String, dynamic>> returnItems,
    required double totalAmount,
    required double taxAmount,
    required double discountAmount,
    required double oldBal,
    required double closingBal,
    required String note,
  }) {
    final b = BytesBuilder();
    void cmd(List<int> c) => b.add(c);
    void line([String text = '']) {
      b.add(utf8.encode('$text\n'));
    }

    final sym = app.currencySymbol == '₹' ? 'Rs' : app.currencySymbol;
    final companyName = (app.activeCompany?['name'] ?? 'Eazy Accounts').toString();

    cmd([0x1B, 0x40]); // ESC @ initialize
    cmd([0x1B, 0x61, 0x01]); // Center
    cmd([0x1B, 0x45, 0x01]); // Bold on
    cmd([0x1D, 0x21, 0x11]); // Double height + width
    line(companyName);
    cmd([0x1D, 0x21, 0x00]); // Normal size
    line('$voucherType VOUCHER');
    cmd([0x1B, 0x45, 0x00]); // Bold off

    cmd([0x1B, 0x61, 0x00]); // Left
    line('--------------------------------');
    line('Account: $partyName');
    line('Date   : ${date.toIso8601String().split('T').first}');
    line('--------------------------------');

    if (items.isNotEmpty) {
      cmd([0x1B, 0x45, 0x01]);
      line('Item        NW    Rate    Amount');
      cmd([0x1B, 0x45, 0x00]);
      for (final it in items) {
        final name = (it['item_name'] ?? '').toString().padRight(10).substring(0, 10);
        final nw = toDouble(it['quantity']).abs().toStringAsFixed(2).padLeft(6);
        final rate = toDouble(it['rate1']).toStringAsFixed(1).padLeft(7);
        final amt = toDouble(it['total1']).abs().toStringAsFixed(1).padLeft(8);
        line('$name$nw$rate$amt');
      }
      line('--------------------------------');
    }

    if (returnItems.isNotEmpty) {
      line('Return Items:');
      for (final it in returnItems) {
        line(' - ${it['item_name']}: ${toDouble(it['quantity']).abs().toStringAsFixed(2)} = $sym ${toDouble(it['total1']).abs().toStringAsFixed(2)}');
      }
      line('--------------------------------');
    }

    if (discountAmount > 0) {
      line('Discount    : $sym ${discountAmount.toStringAsFixed(2)}');
    }
    if (taxAmount > 0) {
      line('GST / Tax   : $sym ${taxAmount.toStringAsFixed(2)}');
    }
    cmd([0x1B, 0x45, 0x01]);
    line('Voucher Total: ${LegacyBalance.formatSigned(totalAmount, sym)}');
    cmd([0x1B, 0x45, 0x00]);
    line('Old Balance  : ${LegacyBalance.formatSigned(oldBal, sym)}');
    line('Closing Bal  : ${LegacyBalance.formatSigned(closingBal, sym)}');
    if (note.trim().isNotEmpty) {
      line('Note: ${note.trim()}');
    }
    line('--------------------------------');
    cmd([0x1B, 0x61, 0x01]);
    line('Thank You!');
    line('');
    line('');
    line('');
    cmd([0x1D, 0x56, 0x00]); // Cut paper if supported
    return b.toBytes();
  }

  /// Shows legacy DeviceListActivity-style Bluetooth Printer Connection Dialog
  static Future<bool> showPrinterDialog(BuildContext context, {Uint8List? receiptBytes}) async {
    if (Platform.isIOS) {
      if (receiptBytes == null && context.mounted) {
        await showDialog(
          context: context,
          builder: (_) => AlertDialog(
            title: const Text('Printer Setup (iPhone / iOS)'),
            content: const Text('On iPhone, tap the Bluetooth/Print or Share icon inside any Voucher to print directly via iOS AirPrint or share receipt PDF.'),
            actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('OK'))],
          ),
        );
      }
      return false;
    }
    final res = await showDialog<bool>(
      context: context,
      builder: (_) => _BluetoothPrinterDialog(receiptBytes: receiptBytes),
    );
    return res == true;
  }
}

class _BluetoothPrinterDialog extends StatefulWidget {
  final Uint8List? receiptBytes;
  const _BluetoothPrinterDialog({this.receiptBytes});

  @override
  State<_BluetoothPrinterDialog> createState() => _BluetoothPrinterDialogState();
}

class _BluetoothPrinterDialogState extends State<_BluetoothPrinterDialog> {
  Map<String, dynamic> status = {};
  List<Map<String, String>> paired = [];
  List<Map<String, String>> scanned = [];
  bool loading = true;
  bool scanning = false;
  bool busy = false;
  String? msg;

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    setState(() => loading = true);
    try {
      status = await BluetoothPrinterService.getStatus();
      if (status['enabled'] == true) {
        paired = await BluetoothPrinterService.getPairedDevices();
      }
    } catch (e) {
      msg = e.toString();
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  Future<void> _scan() async {
    setState(() {
      scanning = true;
      msg = 'Scanning nearby Bluetooth printers...';
    });
    try {
      scanned = await BluetoothPrinterService.scanDevices();
      msg = scanned.isEmpty ? 'No new printers found. Pair printer in Android Bluetooth settings if needed.' : null;
    } catch (e) {
      msg = e.toString();
    } finally {
      if (mounted) setState(() => scanning = false);
    }
  }

  Future<void> _connectAndMaybePrint(Map<String, String> dev) async {
    setState(() {
      busy = true;
      msg = 'Connecting to ${dev['name']}...';
    });
    try {
      final ok = await BluetoothPrinterService.connect(dev['address'] ?? '', dev['name'] ?? 'Printer');
      if (ok) {
        status = await BluetoothPrinterService.getStatus();
        if (widget.receiptBytes != null) {
          await BluetoothPrinterService.printEscPos(widget.receiptBytes!);
          if (mounted) Navigator.pop(context, true);
          return;
        }
        msg = 'Connected to ${dev['name']}';
      }
    } catch (e) {
      msg = 'Connection failed: $e';
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final connected = status['connected'] == true;
    final enabled = status['enabled'] == true;

    return AlertDialog(
      title: Row(
        children: [
          const Icon(Icons.bluetooth, color: AppTheme.primaryDark),
          const SizedBox(width: 8),
          const Expanded(child: Text('Bluetooth Receipt Printer')),
          if (connected) const Icon(Icons.check_circle, color: Colors.green, size: 20),
        ],
      ),
      content: SizedBox(
        width: double.maxFinite,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (connected)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(8),
                  margin: const EdgeInsets.only(bottom: 8),
                  color: Colors.green.withValues(alpha: 0.12),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Connected: ${status['deviceName'] ?? status['deviceAddress']}',
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                        ),
                      ),
                      TextButton(
                        onPressed: () async {
                          await BluetoothPrinterService.disconnect();
                          _init();
                        },
                        child: const Text('Disconnect', style: TextStyle(color: Colors.red)),
                      ),
                    ],
                  ),
                ),
              if (connected && widget.receiptBytes != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      icon: const Icon(Icons.print),
                      label: const Text('PRINT RECEIPT NOW'),
                      onPressed: busy
                          ? null
                          : () async {
                              setState(() => busy = true);
                              try {
                                await BluetoothPrinterService.printEscPos(widget.receiptBytes!);
                                if (mounted) Navigator.pop(context, true);
                              } catch (e) {
                                setState(() {
                                  busy = false;
                                  msg = 'Print failed: $e';
                                });
                              }
                            },
                    ),
                  ),
                ),
              if (!enabled)
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    icon: const Icon(Icons.bluetooth_searching),
                    label: const Text('Enable Bluetooth'),
                    onPressed: () async {
                      await BluetoothPrinterService.requestEnable();
                      await Future.delayed(const Duration(seconds: 2));
                      _init();
                    },
                  ),
                ),
              if (msg != null)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Text(msg!, style: const TextStyle(fontSize: 12, color: AppTheme.primaryDark)),
                ),
              if (loading)
                const Padding(
                  padding: EdgeInsets.all(16),
                  child: Center(child: CircularProgressIndicator()),
                )
              else ...[
                Container(
                  width: double.infinity,
                  color: const Color(0xFF666666),
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  child: const Text('Paired devices', style: TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold)),
                ),
                if (paired.isEmpty)
                  const Padding(
                    padding: EdgeInsets.all(8),
                    child: Text('No paired Bluetooth printers found.', style: TextStyle(fontSize: 12, color: Colors.black54)),
                  )
                else
                  ...paired.map((d) => ListTile(
                        dense: true,
                        leading: const Icon(Icons.print, color: AppTheme.primaryDark),
                        title: Text(d['name'] ?? 'Printer'),
                        subtitle: Text(d['address'] ?? ''),
                        onTap: busy ? null : () => _connectAndMaybePrint(d),
                      )),
                if (scanned.isNotEmpty) ...[
                  Container(
                    width: double.infinity,
                    color: const Color(0xFF666666),
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    child: const Text('Other available devices', style: TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold)),
                  ),
                  ...scanned.map((d) => ListTile(
                        dense: true,
                        leading: const Icon(Icons.bluetooth, color: AppTheme.primaryDark),
                        title: Text(d['name'] ?? 'BT Device'),
                        subtitle: Text(d['address'] ?? ''),
                        onTap: busy ? null : () => _connectAndMaybePrint(d),
                      )),
                ],
              ],
            ],
          ),
        ),
      ),
      actions: [
        if (enabled)
          TextButton(
            onPressed: scanning ? null : _scan,
            child: Text(scanning ? 'Scanning...' : 'Scan'),
          ),
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Close'),
        ),
      ],
    );
  }
}
