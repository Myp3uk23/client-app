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
    'pro', 'plus', 'max', 'mini', 'ultra', 'lite', 'se', '5g', 'note', 'e'
  };

  static const _genericTokens = {
    'samsung', 'galaxy', 'apple', 'xiaomi', 'poco', 'huawei', 'honor',
    'realme', 'oppo', 'vivo', 'tecno', 'infinix', 'itel', 'nokia',
    'motorola', 'sony', 'meizu', 'zte', 'oneplus', 'google', 'nothing',
    'дисплей', 'дисплейный', 'модуль', 'экран', 'акб', 'аккумулятор',
    'аккумуляторная', 'батарея', 'оригинал', 'ориг', 'original', '100', 'шт',
  };

  bool _isAlphaNum(int code) {
    return (code >= 48 && code <= 57) ||
        (code >= 65 && code <= 90) ||
        (code >= 97 && code <= 122) ||
        (code >= 1040 && code <= 1103) ||
        code == 1025 ||
        code == 1105;
  }

  String _normalize(String s) {
    return s
        .toLowerCase()
        .replaceAll(RegExp(r'\([^)]*\)'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  bool _matchesModel(String memsName, String localModel) {
    final local = _normalize(localModel);
    final mems = _normalize(memsName);
    if (local.isEmpty) return false;

    final tokens = local.split(' ').where((t) => t.isNotEmpty).toList();
    final specific = tokens.where((t) => !_genericTokens.contains(t)).toList();
    final phrase = (specific.isNotEmpty ? specific : tokens).join(' ');
    if (phrase.isEmpty) return false;

    int start = 0;
    while (true) {
      final idx = mems.indexOf(phrase, start);
      if (idx < 0) return false;

      final end = idx + phrase.length;
      final beforeOk = idx == 0 || !_isAlphaNum(mems.codeUnitAt(idx - 1));
      final afterOk = end >= mems.length || !_isAlphaNum(mems.codeUnitAt(end));

      if (beforeOk && afterOk) {
        var tail = mems.substring(end).trimLeft();
        tail = tail.replaceFirst(RegExp(r'^[^a-zа-яё0-9]+'), '');
        final nextWord = tail.isEmpty
            ? ''
            : tail.split(RegExp(r'[^a-zа-яё0-9]+')).first;

        final phraseTokens = phrase.split(' ');
        if (nextWord.isEmpty ||
            !_suffixWords.contains(nextWord) ||
            phraseTokens.contains(nextWord)) {
          return true;
        }
      }

      start = idx + 1;
    }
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
