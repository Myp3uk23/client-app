Future<void> setMeta(String key, String value) async {
    final database = await db;
    await database.insert(
      'meta',
      {'key': key, 'value': value},
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  // ---------- Прайс ремонта (дисплей/АКБ/и др.) ----------

  Future<int> getRepairPricesCount() async {
    final database = await db;
    final res = await database.rawQuery('SELECT COUNT(*) AS c FROM repair_prices');
    return Sqflite.firstIntValue(res) ?? 0;
  }

  Future<void> replaceRepairPrices(
    List<Map<String, dynamic>> items,
    String version,
  ) async {
    final database = await db;
    await database.transaction((txn) async {
      await txn.delete('repair_prices');
      final batch = txn.batch();
      for (final item in items) {
        batch.insert('repair_prices', {
          'category': item['category'],
          'brand': item['brand'],
          'model': item['model'],
          'price': (item['price'] as num).toDouble(),
        });
      }
      await batch.commit(noResult: true);
      await txn.insert(
        'meta',
        {'key': 'prices_version', 'value': version},
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    });
  }

  Future<List<String>> getRepairBrands(String category) async {
    final database = await db;
    final rows = await database.rawQuery(
      'SELECT DISTINCT brand FROM repair_prices WHERE category = ? ORDER BY brand COLLATE NOCASE',
      [category],
    );
    return rows.map((e) => e['brand'] as String).toList();
  }

  Future<List<Map<String, dynamic>>> getRepairModels(
    String category,
    String brand,
  ) async {
    final database = await db;
    return database.query(
      'repair_prices',
      where: 'category = ? AND brand = ?',
      whereArgs: [category, brand],
      orderBy: 'model COLLATE NOCASE',
    );
  }

  Future<double?> getRepairPrice(
    String category,
    String brand,
    String model,
  ) async {
    final database = await db;
    final rows = await database.query(
      'repair_prices',
      where: 'category = ? AND brand = ? AND model = ?',
      whereArgs: [category, brand, model],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return (rows.first['price'] as num).toDouble();
  }
}
