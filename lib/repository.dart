import 'dart:convert';
import 'package:flutter/services.dart' show rootBundle;
import 'db.dart';

/// Посредник между экранами и данными.
/// При переезде на сервер меняем реализацию только здесь.
class Repository {
  static final Repository instance = Repository._();
  Repository._();

  final _db = DatabaseHelper.instance;

  // ---------- Пользователи ----------

  Future<int?> register(String login, String password, String phone) {
    return _db.registerUser(login, password, phone);
  }

  Future<Map<String, dynamic>?> login(String login, String password) {
    return _db.loginUser(login, password);
  }

  // ---------- Услуги ----------

  Future<List<Map<String, dynamic>>> getServices() {
    return _db.getServices();
  }

  Future<int> addService(String name, double price) {
    return _db.addService(name, price);
  }

  Future<int> deleteService(int id) {
    return _db.deleteService(id);
  }

  // ---------- Прайс ремонта ----------

  /// Загружает прайс из assets/prices.json, если версия изменилась.
  Future<void> syncBundledPrices({bool force = false}) async {
    try {
      final raw = await rootBundle.loadString('assets/prices.json');
      final data = jsonDecode(raw) as Map<String, dynamic>;
      final version = (data['version'] ?? '').toString();
      final currentVersion = await _db.getMeta('prices_version');
      final count = await _db.getRepairPricesCount();

      if (!force && currentVersion == version && count > 0) {
        return;
      }

      final items = ((data['items'] ?? []) as List)
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
      if (items.isEmpty) return;

      await _db.replaceRepairPrices(items, version);
    } catch (_) {
      // Если asset недоступен — работаем с тем, что уже есть в базе
    }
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

  Future<double?> getRepairPrice(
    String category,
    String brand,
    String model,
  ) {
    return _db.getRepairPrice(category, brand, model);
  }
}
