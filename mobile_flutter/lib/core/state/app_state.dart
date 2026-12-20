import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../api/api_client.dart';

class AppState extends ChangeNotifier {
  static const defaultApiUrl = 'https://jnd-easy-accounts-api.onrender.com/api/v1';
  final FlutterSecureStorage _secure = const FlutterSecureStorage();
  final ApiClient api = ApiClient(baseUrl: defaultApiUrl);

  Map<String, dynamic>? user;
  Map<String, dynamic>? activeCompany;
  Map<String, String> companyConfig = {};
  bool initialized = false;
  bool pinVerified = false;

  Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    final savedUrl = prefs.getString('api_base_url');
    if (savedUrl != null && savedUrl.isNotEmpty) {
      api.baseUrl = savedUrl;
    }
    final token = await _secure.read(key: 'auth_token');
    if (token != null && token.isNotEmpty) {
      api.token = token;
      try {
        final res = await api.get('/auth/me');
        user = Map<String, dynamic>.from(res['user']);
      } catch (_) {
        await logout();
      }
    }
    initialized = true;
    notifyListeners();
  }

  Future<void> setApiUrl(String url) async {
    final clean = url.trim();
    api.baseUrl = clean;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('api_base_url', clean);
    notifyListeners();
  }

  Future<void> login(String email, String password) async {
    final res = await api.post('/auth/login', {
      'email': email.trim(),
      'password': password,
      'device_name': 'android-app',
    });
    api.token = res['token'].toString();
    user = Map<String, dynamic>.from(res['user']);
    await _secure.write(key: 'auth_token', value: api.token);
    pinVerified = true;
    notifyListeners();
  }

  Future<void> register(String name, String email, String phone, String password) async {
    final res = await api.post('/auth/register', {
      'name': name.trim(),
      'email': email.trim(),
      'phone': phone.trim(),
      'password': password,
      'password_confirmation': password,
    });
    api.token = res['token'].toString();
    user = Map<String, dynamic>.from(res['user']);
    await _secure.write(key: 'auth_token', value: api.token);
    pinVerified = true;
    notifyListeners();
  }

  Future<void> logout() async {
    try {
      if (api.token != null) await api.post('/auth/logout');
    } catch (_) {}
    api.token = null;
    api.companyId = null;
    user = null;
    activeCompany = null;
    companyConfig = {};
    pinVerified = false;
    await _secure.delete(key: 'auth_token');
    notifyListeners();
  }

  Future<void> selectCompany(Map<String, dynamic> company) async {
    activeCompany = company;
    api.companyId = int.tryParse(company['id'].toString());
    await refreshCompanyConfig();
    notifyListeners();
  }

  Future<void> refreshCompanyConfig() async {
    if (api.companyId == null) return;
    final res = await api.get('/configurations');
    final list = (res['configurations'] as List? ?? []);
    final map = <String, String>{};
    for (final item in list) {
      map[item['name'].toString()] = (item['value'] ?? '').toString();
    }
    companyConfig = map;
    notifyListeners();
  }

  bool isFeatureEnabled(String key, {bool fallback = false}) {
    final val = companyConfig[key];
    if (val == null) return fallback;
    return val.toLowerCase() == 'yes' || val == 'true' || val == '1';
  }

  String get currencySymbol => (activeCompany?['currency_symbol'] ?? '₹').toString();

  int get decimalPrecision =>
      int.tryParse((activeCompany?['decimal_precision'] ?? 2).toString()) ?? 2;

  String get dateFormatPattern {
    final raw = companyConfig['DateFormat'] ?? activeCompany?['date_format'] ?? 'yyyy-MM-dd';
    return raw.isEmpty ? 'yyyy-MM-dd' : raw;
  }

  String formatDate(dynamic dateInput) {
    if (dateInput == null) return '';
    try {
      final dt = dateInput is DateTime ? dateInput : DateTime.parse(dateInput.toString());
      return DateFormat(dateFormatPattern).format(dt.toLocal());
    } catch (_) {
      return dateInput.toString().split('T').first;
    }
  }

  String formatAmount(num value, {bool withDrCr = false}) {
    final absVal = value.abs().toStringAsFixed(decimalPrecision);
    if (!withDrCr) return '$currencySymbol $absVal';
    final dr = companyConfig['Short_Debit'] ?? '+';
    final cr = companyConfig['Short_Credit'] ?? '-';
    final pos = companyConfig['Short_DrCr_Position'] ?? 'Prefix';
    final tag = value < 0 ? dr : cr;
    if (pos == 'Suffix') return '$currencySymbol $absVal $tag';
    return '$tag $currencySymbol $absVal';
  }
}
