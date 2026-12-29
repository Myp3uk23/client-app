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
      version: 2,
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
      },
      // Для уже установленного приложения (база версии 1)
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2) await _createServices(db);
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

  // ---------- Пользователи ----------

  // Все регистрируются как 'client'. Чтобы проверить роль администратора,
  // поменяйте role на 'admin' в таблице users (например, через
  // Database Inspector в Android Studio) и войдите заново.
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
}
