import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';

String hashPassword(String password) {
  return sha256.convert(utf8.encode(password)).toString();
}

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
      version: 3,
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
        await _createDisplayPrices(db);
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2) await _createServices(db);
        if (oldVersion < 3) await _createDisplayPrices(db);
      },
    );
  }

  Future<void> _createServices(Database db) async {
    await db.execute('''
      CREATE TABLE services(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        price REAL NOT NULL
      )
    ''');
  }

  Future<void> _createDisplayPrices(Database db) async {
    await db.execute('''
      CREATE TABLE display_prices(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        brand TEXT NOT NULL,
        model TEXT NOT NULL,
        price REAL NOT NULL
      )
    ''');

    // Демо-данные (заменятся при загрузке прайса)
    final seeds = [
      {'brand': 'Apple', 'model': 'iPhone 11', 'price': 4500.0},
      {'brand': 'Apple', 'model': 'iPhone 12', 'price': 7500.0},
      {'brand': 'Apple', 'model': 'iPhone 13', 'price': 9500.0},
      {'brand': 'Apple', 'model': 'iPhone 14', 'price': 12000.0},
      {'brand': 'Samsung', 'model': 'Galaxy A52', 'price': 5500.0},
      {'brand': 'Samsung', 'model': 'Galaxy A53', 'price': 6200.0},
      {'brand': 'Xiaomi', 'model': 'Redmi Note 10', 'price': 3200.0},
      {'brand': 'Xiaomi', 'model': 'Redmi Note 12', 'price': 4100.0},
    ];
    final batch = db.batch();
    for (final s in seeds) {
      batch.insert('display_prices', s);
    }
    await batch.commit(noResult: true);
  }

  // ---------- Пользователи ----------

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

  // ---------- Услуги ----------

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

  // ---------- Цены дисплеев ----------

  Future<List<String>> getDisplayBrands() async {
    final database = await db;
    final rows = await database.rawQuery(
      'SELECT DISTINCT brand FROM display_prices ORDER BY brand',
    );
    return rows.map((e) => e['brand'] as String).toList();
  }

  Future<List<Map<String, dynamic>>> getDisplayModels(String brand) async {
    final database = await db;
    return database.query(
      'display_prices',
      where: 'brand = ?',
      whereArgs: [brand],
      orderBy: 'model',
    );
  }

  Future<double?> getDisplayPrice(String brand, String model) async {
    final database = await db;
    final rows = await database.query(
      'display_prices',
      where: 'brand = ? AND model = ?',
      whereArgs: [brand, model],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return (rows.first['price'] as num).toDouble();
  }

  Future<void> replaceDisplayPrices(List<Map<String, dynamic>> items) async {
    final database = await db;
    await database.transaction((txn) async {
      await txn.delete('display_prices');
      final batch = txn.batch();
      for (final item in items) {
        batch.insert('display_prices', {
          'brand': item['brand'],
          'model': item['model'],
          'price': item['price'],
        });
      }
      await batch.commit(noResult: true);
    });
  }
}
