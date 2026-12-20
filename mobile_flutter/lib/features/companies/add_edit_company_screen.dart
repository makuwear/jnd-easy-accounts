import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import '../../core/state/app_state.dart';
import '../../core/theme/app_theme.dart';
import '../settings/currency_picker_screen.dart';

class AddEditCompanyScreen extends StatefulWidget {
  final Map<String, dynamic>? company;
  const AddEditCompanyScreen({super.key, this.company});

  @override
  State<AddEditCompanyScreen> createState() => _AddEditCompanyScreenState();
}

class _AddEditCompanyScreenState extends State<AddEditCompanyScreen> {
  final nameCtrl = TextEditingController();
  final currencyNameCtrl = TextEditingController(text: 'Indian Rupee');
  final currencyCodeCtrl = TextEditingController(text: 'INR');
  final currencySymbolCtrl = TextEditingController(text: '₹');
  final decimalCtrl = TextEditingController(text: '2');
  final addressCtrl = TextEditingController();
  final localityCtrl = TextEditingController();
  final cityCtrl = TextEditingController();
  final stateCtrl = TextEditingController(text: 'Gujarat');
  final gstinCtrl = TextEditingController();
  final contactCtrl = TextEditingController();
  File? logoFile;
  bool saving = false;

  @override
  void initState() {
    super.initState();
    final c = widget.company;
    if (c != null) {
      nameCtrl.text = (c['name'] ?? '').toString();
      currencyNameCtrl.text = (c['currency_name'] ?? 'Indian Rupee').toString();
      currencyCodeCtrl.text = (c['currency_code'] ?? 'INR').toString();
      currencySymbolCtrl.text = (c['currency_symbol'] ?? '₹').toString();
      decimalCtrl.text = (c['decimal_precision'] ?? 2).toString();
      addressCtrl.text = (c['address'] ?? '').toString();
      localityCtrl.text = (c['locality'] ?? '').toString();
      cityCtrl.text = (c['city'] ?? '').toString();
      stateCtrl.text = (c['state'] ?? '').toString();
      gstinCtrl.text = (c['gstin_no'] ?? '').toString();
      contactCtrl.text = (c['contact_no'] ?? '').toString();
    }
  }

  Future<void> _pickCurrency() async {
    final picked = await Navigator.push<Map<String, dynamic>>(
      context,
      MaterialPageRoute(builder: (_) => const CurrencyPickerScreen()),
    );
    if (picked != null) {
      setState(() {
        currencyCodeCtrl.text = picked['code'].toString();
        currencyNameCtrl.text = picked['name'].toString();
        currencySymbolCtrl.text = picked['symbol'].toString();
        decimalCtrl.text = picked['decimal_precision'].toString();
      });
    }
  }

  Future<void> _save() async {
    if (nameCtrl.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Please enter Company Name.')));
      return;
    }
    setState(() => saving = true);
    final app = context.read<AppState>();
    try {
      final body = {
        'name': nameCtrl.text.trim(),
        'currency_code': currencyCodeCtrl.text.trim(),
        'currency_name': currencyNameCtrl.text.trim(),
        'currency_symbol': currencySymbolCtrl.text.trim(),
        'decimal_precision': int.tryParse(decimalCtrl.text) ?? 2,
        'address': addressCtrl.text.trim(),
        'locality': localityCtrl.text.trim(),
        'city': cityCtrl.text.trim(),
        'state': stateCtrl.text.trim(),
        'gstin_no': gstinCtrl.text.trim(),
        'contact_no': contactCtrl.text.trim(),
      };

      Map<String, dynamic> companyRes;
      if (widget.company == null) {
        companyRes = await app.api.post('/companies', body);
      } else {
        await app.selectCompany(widget.company!);
        companyRes = await app.api.put('/company', body);
      }

      if (logoFile != null && companyRes['company'] != null) {
        await app.selectCompany(Map<String, dynamic>.from(companyRes['company']));
        await app.api.uploadFile('/company/logo', 'logo', logoFile!);
      }

      if (!mounted) return;
      Navigator.pop(context, true);
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: LegacyAppBar(
        title: 'Eazy Accounts',
        subtitle: widget.company == null ? 'Add Company' : 'Edit Company',
        actions: [
          IconButton(icon: const Icon(Icons.save), onPressed: saving ? null : _save),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Company Name *')),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(child: TextField(controller: currencyCodeCtrl, readOnly: true, decoration: const InputDecoration(labelText: 'Currency Code'))),
              const SizedBox(width: 8),
              Expanded(child: TextField(controller: currencySymbolCtrl, readOnly: true, decoration: const InputDecoration(labelText: 'Symbol'))),
              const SizedBox(width: 8),
              ElevatedButton(onPressed: _pickCurrency, child: const Text('SELECT COUNTRY CURRENCY')),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(child: TextField(controller: currencyNameCtrl, readOnly: true, decoration: const InputDecoration(labelText: 'Currency Name'))),
              const SizedBox(width: 8),
              SizedBox(width: 110, child: TextField(controller: decimalCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Decimals'))),
            ],
          ),
          const SizedBox(height: 10),
          TextField(controller: addressCtrl, decoration: const InputDecoration(labelText: 'Address')),
          const SizedBox(height: 10),
          TextField(controller: localityCtrl, decoration: const InputDecoration(labelText: 'Locality')),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(child: TextField(controller: cityCtrl, decoration: const InputDecoration(labelText: 'City'))),
              const SizedBox(width: 8),
              Expanded(child: TextField(controller: stateCtrl, decoration: const InputDecoration(labelText: 'State'))),
            ],
          ),
          const SizedBox(height: 10),
          TextField(controller: gstinCtrl, decoration: const InputDecoration(labelText: 'GSTIN No')),
          const SizedBox(height: 10),
          TextField(controller: contactCtrl, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'Contact No')),
          const SizedBox(height: 12),
          Row(
            children: [
              ElevatedButton.icon(
                icon: const Icon(Icons.image),
                label: const Text('PICK COMPANY LOGO'),
                onPressed: () async {
                  final x = await ImagePicker().pickImage(source: ImageSource.gallery);
                  if (x != null) setState(() => logoFile = File(x.path));
                },
              ),
              const SizedBox(width: 12),
              if (logoFile != null) const Text('Logo Selected', style: TextStyle(color: Colors.green)),
            ],
          ),
          const SizedBox(height: 18),
          SizedBox(
            height: 44,
            child: ElevatedButton(
              onPressed: saving ? null : _save,
              child: saving ? const CircularProgressIndicator(color: Colors.white) : const Text('SAVE COMPANY'),
            ),
          ),
        ],
      ),
    );
  }
}
