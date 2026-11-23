
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class DatabaseHelper {
  DatabaseHelper._();
  static final DatabaseHelper instance = DatabaseHelper._();

  static Database? _db;
  static const String _webKey = 'users_web';

  Future<Database> get _database async {
    if (_db != null) return _db!;

    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.windows) {
      sqfliteFfiInit();
      final factory = databaseFactoryFfi;
      final path = join(await factory.getDatabasesPath(), 'lto_app.db');
      _db = await factory.openDatabase(
        path,
        options: OpenDatabaseOptions(version: 1, onCreate: _onCreate),
      );
    } else {
      final path = join(await getDatabasesPath(), 'lto_app.db');
      _db = await openDatabase(path, version: 1, onCreate: _onCreate);
    }

    return _db!;
  }

  Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE users (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        username TEXT NOT NULL,
        email TEXT NOT NULL UNIQUE,
        password TEXT NOT NULL
      )
    ''');
  }

  Future<List<dynamic>> _readWebUsers() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_webKey);
    if (raw == null || raw.isEmpty) return [];
    final decoded = jsonDecode(raw);
    return decoded is List ? decoded : [];
  }

  Future<bool> emailExists(String email) async {
    final target = email.trim().toLowerCase();
    if (target.isEmpty) return false;

    if (kIsWeb) {
      final users = await _readWebUsers();
      return users.any((u) {
        if (u is Map) {
          return (u['email'] ?? '').toString().trim().toLowerCase() == target;
        }
        return false;
      });
    }

    final db = await _database;
    final rows = await db.query(
      'users',
      where: 'LOWER(email) = ?',
      whereArgs: [target],
      limit: 1,
    );
    return rows.isNotEmpty;
  }

  Future<int> registerUser(String username, String email, String password) async {
    final cleanUser = username.trim();
    final cleanEmail = email.trim();

    if (kIsWeb) {
      final users = await _readWebUsers();
      final id = users.length + 1;
      users.add({
        'id': id,
        'username': cleanUser,
        'email': cleanEmail,
        'password': password,
      });
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_webKey, jsonEncode(users));
      return id;
    }

    final db = await _database;
    return db.insert('users', {
      'username': cleanUser,
      'email': cleanEmail,
      'password': password,
    });
  }

  Future<Map<String, dynamic>?> loginUser(String email, String password) async {
    final normalizedEmail = email.trim().toLowerCase();

    if (kIsWeb) {
      final users = await _readWebUsers();
      for (final u in users) {
        if (u is Map) {
          final storedEmail = (u['email'] ?? '').toString().trim().toLowerCase();
          final storedPassword = (u['password'] ?? '').toString();
          if (storedEmail == normalizedEmail && storedPassword == password) {
            return Map<String, dynamic>.from(u);
          }
        }
      }
      return null;
    }

    final db = await _database;
    final rows = await db.query(
      'users',
      where: 'LOWER(email) = ? AND password = ?',
      whereArgs: [normalizedEmail, password],
      limit: 1,
    );

    if (rows.isEmpty) return null;
    return Map<String, dynamic>.from(rows.first);
  }
}

// jhulliane // jhulliane@gmail.com\",\"password\":\"jhulliane\"}]"
// flutter run -d chrome --web-port 64300 (ito server natin)