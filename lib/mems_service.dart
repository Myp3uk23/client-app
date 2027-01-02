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

  static const _suffixWords = {
    'pro', 'plus', 'max', 'mini', 'ultra', 'lite', 'se', '5g', '4g', 'e', 'note'
  };

  static const _genericTokens = {
    'samsung', 'galaxy', 'apple', 'xiaomi', 'poco', 'huawei', 'honor',
    'realme', 'oppo', 'vivo', 'tecno', 'infinix', 'itel', 'nokia',
    'motorola', 'sony', 'meizu', 'zte', 'oneplus', 'google', 'nothing',
    'дисплей', 'дисплейный', 'модуль', 'экран', 'акб', 'аккумулятор',
    'аккумуляторная', 'батарея', 'оригинал', 'ориг', 'original', '100', 'шт',
  };

  bool _matchesModel(String memsName, String localModel) {
    var local = localModel.toLowerCase().replaceAll(RegExp(r'\([^)]*\)'), ' ');
    var mems = memsName.toLowerCase().replaceAll(RegExp(r'\([^)]*\)'), ' ');

    local = local.replaceAll(RegExp(r'\s+'), ' ').trim();
    mems = mems.replaceAll(RegExp(r'\s+'), ' ').trim();

    if (local.isEmpty) return false;

    // Если в локальной модели есть бренд, оставляем его для точности,
    // но убираем слишком общие токены, если после этого что-то осталось.
    final localTokens = local.split(' ').where((t) => t.isNotEmpty).toList();
    final specific = localTokens.where((t) => !_genericTokens.contains(t)).toList();
    final phrase = (specific.isNotEmpty ? specific.join(' ') : local);

    final escaped = RegExp.escape(phrase);
    final re = RegExp(
      '(?<![a-zа-яё0-9])$escaped(?![a-zа-яё0-9])',
      unicode: true,
    );
    final match = re.firstMatch(mems);
    if (match == null) return false;

    // Проверяем, что после найденной фразы нет чужого суффикса
    // (например, локальная "iPhone 11" не должна цеплять "iPhone 11 Pro Max")
    final tail = mems.substring(match.end).trimLeft();
    if (tail.isNotEmpty) {
      final nextWord = tail.split(RegExp(r'[\s,;]+')).first;
      if (_suffixWords.contains(nextWord) && !phrase.contains(nextWord)) {
        return false;
      }
    }

    return true;
  }

  Future<List<MemsItem>> search({
    required String category,
    required String brand,
    required String model,
  }) async {
    final all = await _load();
    if (all.isEmpty) return [];

    final result = <MemsItem>[];
    for (final item in all) {
      if (item.category != category) continue;
      if (item.brand.toLowerCase() != brand.toLowerCase()) continue;
      if (item.price <= 0) continue;
      if (!_matchesModel(item.name, model)) continue;
      result.add(item);
    }

    result.sort((a, b) => a.price.compareTo(b.price));
    return result;
  }
}
