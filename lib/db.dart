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
      version: 1,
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
      },
    );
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
}
