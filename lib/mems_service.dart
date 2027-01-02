import 'dart:convert';
import 'package:flutter/services.dart' show rootBundle;

class MemsItem {
  final String category;
  final String brand;
  final String name;
  final String sku;
  final double price;
  final String warehouse;
  final String available;

  MemsItem({
    required this.category,
    required this.brand,
    required this.name,
    required this.sku,
    required this.price,
    required this.warehouse,
    required this.available,
  });

  factory MemsItem.fromJson(Map<String, dynamic> j) => MemsItem(
        category: (j['category'] ?? '').toString(),
        brand: (j['brand'] ?? '').toString(),
        name: (j['name'] ?? '').toString(),
        sku: (j['sku'] ?? '').toString(),
        price: (j['price'] as num?)?.toDouble() ?? 0,
        warehouse: (j['warehouse'] ?? '').toString(),
        available: (j['available'] ?? '').toString(),
      );
}

/// Вспомогательный склад MEMS TECH.
/// Данные загружаются из assets/mems_prices.json (синхронизируется на GitHub Actions).
class MemsService {
  static final MemsService instance = MemsService._();
  MemsService._();

  List<MemsItem>? _cache;

  Future<List<MemsItem>> _load() async {
    if (_cache != null) return _cache!;
    try {
      final raw = await rootBundle.loadString('assets/mems_prices.json');
      final data = jsonDecode(raw) as Map<String, dynamic>;
      final items = ((data['items'] ?? []) as List)
          .whereType<Map>()
          .map((e) => MemsItem.fromJson(Map<String, dynamic>.from(e)))
          .toList();
      _cache = items;
      return items;
    } catch (_) {
      _cache = [];
      return [];
    }
  }

  Future<List<MemsItem>> search({
    required String category,
    required String brand,
    required String model,
  }) async {
    final all = await _load();
    if (all.isEmpty) return [];

    final tokens = model
        .toLowerCase()
        .split(RegExp(r'[\s/\-]+'))
        .where((t) => t.length >= 2)
        .toList();
    if (tokens.isEmpty) return [];

    return all.where((item) {
      if (item.category != category) return false;
      final n = item.name.toLowerCase();
      return tokens.any((t) => n.contains(t));
    }).toList()
      ..sort((a, b) => a.price.compareTo(b.price));
  }
}
