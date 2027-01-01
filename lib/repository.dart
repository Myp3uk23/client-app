import 'dart:convert';
import 'package:flutter/services.dart' show rootBundle;
import 'package:http/http.dart' as http;
import 'db.dart';

class Repository {
  static final Repository instance = Repository._();
  Repository._();

  final _db = DatabaseHelper.instance;

  static const _pricesUrl =
      'https://github.com/Myp3uk23/client-app/releases/latest/download/prices.json';

  Future<int?> register(String login, String password, String phone) {
    return _db.registerUser(login, password, phone);
  }

  Future<Map<String, dynamic>?> login(String login, String password) {
    return _db.loginUser(login, password);
  }

  Future<List<Map<String, dynamic>>> getServices() {
    return _db.getServices();
  }

  Future<int> addService(String name, double price) {
    return _db.addService(name, price);
  }

  Future<int> deleteService(int id) {
    return _db.deleteService(id);
  }

  Future<void> syncPrices({bool force = false}) async {
    try {
      final response = await http
          .get(Uri.parse(_pricesUrl))
          .timeout(const Duration(seconds: 15));
      if (response.statusCode == 200) {
        final body = utf8.decode(response.bodyBytes);
        final ok = await _applyPricesJson(body, force: force);
        if (ok) return;
      }
    } catch (_) {}

    await syncBundledPrices(force: force);
  }

  Future<void> syncBundledPrices({bool force = false}) async {
    try {
      final raw = await rootBundle.loadString('assets/prices.json');
      await _applyPricesJson(raw, force: force);
    } catch (_) {}
  }

  Future<bool> _applyPricesJson(String raw, {bool force = false}) async {
    final data = jsonDecode(raw) as Map<String, dynamic>;
    final version = (data['version'] ?? '').toString();
    final currentVersion = await _db.getMeta('prices_version');
    final count = await _db.getRepairPricesCount();

    if (!force && currentVersion == version && count > 0) {
      return true;
    }

    final items = ((data['items'] ?? []) as List)
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
    if (items.isEmpty) return false;

    await _db.replaceRepairPrices(items, version);
    return true;
  }

  Future<List<String>> getRepairBrands(String category) {
    return _db.getRepairBrands(category);
  }

  Future<List<Map<String, dynamic>>> getRepairModels(
    String category,
    String brand,
  ) {
    return _db.getRepairModels(category, brand);
  }

  Future<Map<String, dynamic>?> getRepairPriceInfo(
    String category,
    String brand,
    String model,
  ) {
    return _db.getRepairPriceInfo(category, brand, model);
  }
}
