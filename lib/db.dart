import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';

String hashPassword(String password) {
  return sha256.convert(utf8.encode(password)).toString();
}

int _naturalCompare(String a, String b) {
  final ra = RegExp(r'(\d+)|(\D+)')
      .allMatches(a.toLowerCase())
      .map((m) => m.group(0)!)
      .toList();
  final rb = RegExp(r'(\d+)|(\D+)')
      .allMatches(b.toLowerCase())
      .map((m) => m.group(0)!)
      .toList();
  for (var i = 0; i < ra.length && i < rb.length; i++) {
    final x = ra[i];
    final y = rb[i];
    final nx = int.tryParse(x);
    final ny = int.tryParse(y);
    if (nx != null && ny != null) {
      if (nx != ny) return nx.compareTo(ny);
    } else {
      final c = x.compareTo(y);
      if (c != 0) return c;
    }
  }
  return ra.length.compareTo(rb.length);
}

const _brandOrder = [
  'Apple',
  'Samsung',
  'Xiaomi',
  'Honor',
  'Huawei',
  'Realme',
  'OPPO',
  'Vivo',
  'Tecno',
  'Infinix',
  'Nokia',
  'Motorola',
  'Sony',
  'OnePlus',
  'Google',
  'Meizu',
  'ZTE',
  'Nothing',
  'Другие',
];

class DatabaseHelper {
  static final DatabaseHelper instance = DatabaseHelper._();
  static Database? _db;

  DatabaseHelper._();

  Future<Database> get db async {
    _db ??= await _initDb();
    return _db!;
  }

  Future<Database> _initDb() async {
    final path = join(await getDatabasesPath(), 'client_app.db');
    return openDatabase(
      path,
      version: 8,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE users(
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            login TEXT UNIQUE NOT NULL,
            password TEXT NOT NULL,
            phone TEXT NOT NULL,
            role TEXT NOT NULL DEFAULT 'client'
          )
        ''');
        await _createServices(db);
        await _createDisplayPricesLegacy(db);
        await _createRepairPrices(db);
        await _createMeta(db);
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2) await _createServices(db);
        if (oldVersion < 3) await _createDisplayPricesLegacy(db);
        if (oldVersion < 8) {
          await db.execute('DROP TABLE IF EXISTS repair_prices');
          await db.execute('DROP TABLE IF EXISTS meta');
          await _createRepairPrices(db);
          await _createMeta(db);
        }
      },
    );
  }

  Future<void> _createServices(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS services(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        price REAL NOT NULL
      )
    ''');
  }

  Future<void> _createDisplayPricesLegacy(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS display_prices(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        brand TEXT NOT NULL,
        model TEXT NOT NULL,
        price REAL NOT NULL
      )
    ''');
  }

  Future<void> _createRepairPrices(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS repair_prices(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        category TEXT NOT NULL,
        brand TEXT NOT NULL,
        model TEXT NOT NULL,
        price REAL NOT NULL,
        variants_json TEXT NOT NULL
      )
    ''');
  }

  Future<void> _createMeta(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS meta(
        key TEXT PRIMARY KEY,
        value TEXT NOT NULL
      )
    ''');
  }

  Future<int?> registerUser(String login, String password, String phone) async {
    final database = await db;
    try {
      return await database.insert('users', {
        'login': login,
        'password': hashPassword(password),
        'phone': phone,
        'role': 'client',
      });
    } catch (e) {
      return null;
    }
  }

  Future<Map<String, dynamic>?> loginUser(String login, String password) async {
    final database = await db;
    final result = await database.query(
      'users',
      where: 'login = ? AND password = ?',
      whereArgs: [login, hashPassword(password)],
    );
    if (result.isEmpty) return null;
    return result.first;
  }

  Future<List<Map<String, dynamic>>> getServices() async {
    final database = await db;
    return database.query('services', orderBy: 'id DESC');
  }

  Future<int> addService(String name, double price) async {
    final database = await db;
    return database.insert('services', {'name': name, 'price': price});
  }

  Future<int> deleteService(int id) async {
    final database = await db;
    return database.delete('services', where: 'id = ?', whereArgs: [id]);
  }

  Future<String?> getMeta(String key) async {
    final database = await db;
    final rows = await database.query(
      'meta',
      where: 'key = ?',
      whereArgs: [key],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return rows.first['value'] as String?;
  }

  Future<void> setMeta(String key, String value) async {
    final database = await db;
    await database.insert(
      'meta',
      {'key': key, 'value': value},
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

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
        final variants = (item['variants'] ?? []) as List;
        batch.insert('repair_prices', {
          'category': item['category'],
          'brand': item['brand'],
          'model': item['model'],
          'price': (item['price'] as num).toDouble(),
          'variants_json': jsonEncode(variants),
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
      'SELECT DISTINCT brand FROM repair_prices WHERE category = ?',
      [category],
    );
    final brands = rows.map((e) => e['brand'] as String).toList();
    brands.sort((a, b) {
      final ia = _brandOrder.indexOf(a);
      final ib = _brandOrder.indexOf(b);
      if (ia >= 0 && ib >= 0) return ia.compareTo(ib);
      if (ia >= 0) return -1;
      if (ib >= 0) return 1;
      return a.toLowerCase().compareTo(b.toLowerCase());
    });
    return brands;
  }

  Future<List<Map<String, dynamic>>> getRepairModels(
    String category,
    String brand,
  ) async {
    final database = await db;
    final rows = await database.query(
      'repair_prices',
      where: 'category = ? AND brand = ?',
      whereArgs: [category, brand],
    );
    // Копируем в новый изменяемый список — это и лечит поломку выбора модели
    final models = rows
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
    models.sort((a, b) => _naturalCompare(
          (a['model'] ?? '').toString(),
          (b['model'] ?? '').toString(),
        ));
    return models;
  }

  Future<Map<String, dynamic>?> getRepairPriceInfo(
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

    List<Map<String, dynamic>> variants = [];
    try {
      final decoded = jsonDecode(rows.first['variants_json'] as String? ?? '[]');
      if (decoded is List) {
        variants = decoded
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
      }
    } catch (_) {}

    if (variants.isEmpty) {
      variants.add({
        'label': 'Оригинал / Стандарт',
        'price': (rows.first['price'] as num).toDouble(),
        'is_budget': false,
      });
    }

    return {
      'price': (rows.first['price'] as num).toDouble(),
      'variants': variants,
    };
  }
}
