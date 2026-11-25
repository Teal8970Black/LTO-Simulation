import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../coponents/scoring_system.dart';
import '../coponents/violations.dart';

class DatabaseHelper {
  DatabaseHelper._();
  static final DatabaseHelper instance = DatabaseHelper._();

  static Database? _db;
  static const String _webKey = 'users_web';
  static const String _webScoresKey = 'exam_results_web';
  static const String _webViolationLogsKey = 'violation_logs_web';
  static const String _webUserProgressKey = 'user_progress_web';

  Future<Database> get _database async {
    if (_db != null) return _db!;

    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.windows) {
      sqfliteFfiInit();
      final factory = databaseFactoryFfi;
      final path = join(await factory.getDatabasesPath(), 'lto_app.db');
      _db = await factory.openDatabase(
        path,
        options: OpenDatabaseOptions(
          version: 3,
          onCreate: _onCreate,
          onUpgrade: _onUpgrade,
        ),
      );
    } else {
      final path = join(await getDatabasesPath(), 'lto_app.db');
      _db = await openDatabase(
        path,
        version: 3,
        onCreate: _onCreate,
        onUpgrade: _onUpgrade,
      );
    }

    return _db!;
  }

  Future<void> _onCreate(Database db, int version) async {
    // 1. USERS (ERD)
    await db.execute('''
      CREATE TABLE users (
        user_id INTEGER PRIMARY KEY AUTOINCREMENT,
        username TEXT NOT NULL,
        email TEXT NOT NULL UNIQUE,
        password_hash TEXT NOT NULL,
        license_target TEXT NOT NULL DEFAULT 'Non-Professional',
        demerit_points INTEGER NOT NULL DEFAULT 0,
        created_at TEXT NOT NULL
      )
    ''');

    // 2. SCENARIOS (ERD)
    await db.execute('''
      CREATE TABLE scenarios (
        scenario_id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        difficulty TEXT NOT NULL,
        base_passing_scr INTEGER NOT NULL DEFAULT 80
      )
    ''');

    // 3. LTO_RULES (ERD)
    await db.execute('''
      CREATE TABLE lto_rules (
        rule_id TEXT PRIMARY KEY,
        code_name TEXT NOT NULL,
        title TEXT NOT NULL,
        description TEXT NOT NULL,
        fine_amount REAL NOT NULL DEFAULT 1000.0,
        demerit_penalty INTEGER NOT NULL,
        violation_type TEXT NOT NULL
      )
    ''');

    // 4. LTO_TRAFFIC_SIGNS (ERD)
    await db.execute('''
      CREATE TABLE lto_traffic_signs (
        sign_id TEXT PRIMARY KEY,
        sign_code TEXT NOT NULL,
        category TEXT NOT NULL,
        name TEXT NOT NULL,
        asset_path TEXT NOT NULL,
        associated_rule_id TEXT,
        FOREIGN KEY (associated_rule_id) REFERENCES lto_rules(rule_id)
      )
    ''');

    // 5. USER_PROGRESS (ERD)
    await db.execute('''
      CREATE TABLE user_progress (
        progress_id INTEGER PRIMARY KEY AUTOINCREMENT,
        user_id INTEGER NOT NULL,
        scenario_id TEXT NOT NULL,
        high_score INTEGER NOT NULL DEFAULT 0,
        is_unlocked INTEGER NOT NULL DEFAULT 1,
        FOREIGN KEY (user_id) REFERENCES users(user_id),
        FOREIGN KEY (scenario_id) REFERENCES scenarios(scenario_id)
      )
    ''');

    // 6. VIOLATION_LOGS (ERD)
    await db.execute('''
      CREATE TABLE violation_logs (
        log_id INTEGER PRIMARY KEY AUTOINCREMENT,
        user_id INTEGER NOT NULL,
        attempt_id INTEGER,
        scenario_id TEXT NOT NULL,
        rule_id TEXT NOT NULL,
        sign_id TEXT,
        timestamp TEXT NOT NULL,
        FOREIGN KEY (user_id) REFERENCES users(user_id),
        FOREIGN KEY (scenario_id) REFERENCES scenarios(scenario_id),
        FOREIGN KEY (rule_id) REFERENCES lto_rules(rule_id),
        FOREIGN KEY (sign_id) REFERENCES lto_traffic_signs(sign_id)
      )
    ''');

    // Exam attempts summary table (used by ProgressScreen)
    await _createExamResultsTable(db);

    // Seed lookup tables (scenarios, lto_rules, lto_traffic_signs)
    await _seedReferenceData(db);
  }

  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) {
      await _createExamResultsTable(db);
    }
    if (oldVersion < 3) {
      // Recreate users table with full ERD columns while migrating existing rows
      await db.execute('ALTER TABLE users RENAME TO users_old');
      await db.execute('''
        CREATE TABLE users (
          user_id INTEGER PRIMARY KEY AUTOINCREMENT,
          username TEXT NOT NULL,
          email TEXT NOT NULL UNIQUE,
          password_hash TEXT NOT NULL,
          license_target TEXT NOT NULL DEFAULT 'Non-Professional',
          demerit_points INTEGER NOT NULL DEFAULT 0,
          created_at TEXT NOT NULL
        )
      ''');
      await db.execute('''
        INSERT INTO users (user_id, username, email, password_hash, created_at)
        SELECT id, username, email, password, '${DateTime.now().toIso8601String()}'
        FROM users_old
      ''');
      await db.execute('DROP TABLE users_old');

      await db.execute('''
        CREATE TABLE IF NOT EXISTS scenarios (
          scenario_id TEXT PRIMARY KEY,
          name TEXT NOT NULL,
          difficulty TEXT NOT NULL,
          base_passing_scr INTEGER NOT NULL DEFAULT 80
        )
      ''');

      await db.execute('''
        CREATE TABLE IF NOT EXISTS lto_rules (
          rule_id TEXT PRIMARY KEY,
          code_name TEXT NOT NULL,
          title TEXT NOT NULL,
          description TEXT NOT NULL,
          fine_amount REAL NOT NULL DEFAULT 1000.0,
          demerit_penalty INTEGER NOT NULL,
          violation_type TEXT NOT NULL
        )
      ''');

      await db.execute('''
        CREATE TABLE IF NOT EXISTS lto_traffic_signs (
          sign_id TEXT PRIMARY KEY,
          sign_code TEXT NOT NULL,
          category TEXT NOT NULL,
          name TEXT NOT NULL,
          asset_path TEXT NOT NULL,
          associated_rule_id TEXT,
          FOREIGN KEY (associated_rule_id) REFERENCES lto_rules(rule_id)
        )
      ''');

      await db.execute('''
        CREATE TABLE IF NOT EXISTS user_progress (
          progress_id INTEGER PRIMARY KEY AUTOINCREMENT,
          user_id INTEGER NOT NULL,
          scenario_id TEXT NOT NULL,
          high_score INTEGER NOT NULL DEFAULT 0,
          is_unlocked INTEGER NOT NULL DEFAULT 1,
          FOREIGN KEY (user_id) REFERENCES users(user_id),
          FOREIGN KEY (scenario_id) REFERENCES scenarios(scenario_id)
        )
      ''');

      await db.execute('''
        CREATE TABLE IF NOT EXISTS violation_logs (
          log_id INTEGER PRIMARY KEY AUTOINCREMENT,
          user_id INTEGER NOT NULL,
          attempt_id INTEGER,
          scenario_id TEXT NOT NULL,
          rule_id TEXT NOT NULL,
          sign_id TEXT,
          timestamp TEXT NOT NULL,
          FOREIGN KEY (user_id) REFERENCES users(user_id),
          FOREIGN KEY (scenario_id) REFERENCES scenarios(scenario_id),
          FOREIGN KEY (rule_id) REFERENCES lto_rules(rule_id),
          FOREIGN KEY (sign_id) REFERENCES lto_traffic_signs(sign_id)
        )
      ''');

      await _seedReferenceData(db);
    }
  }

  Future<void> _createExamResultsTable(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS exam_results (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        username TEXT NOT NULL,
        score INTEGER NOT NULL,
        passed INTEGER NOT NULL,
        violations TEXT NOT NULL,
        played_at TEXT NOT NULL
      )
    ''');
  }

  Future<void> _seedReferenceData(Database db) async {
    final batch = db.batch();

    // Seed SCENARIOS
    const scenarios = [
      {
        'scenario_id': 'zone_intersection',
        'name': 'Signalized Intersection & Yellow Box',
        'difficulty': 'Medium',
        'base_passing_scr': 80,
      },
      {
        'scenario_id': 'zone_school_pedestrian',
        'name': 'School Zone & Pedestrian Crossing',
        'difficulty': 'Easy',
        'base_passing_scr': 80,
      },
      {
        'scenario_id': 'zone_rotunda',
        'name': 'Rotunda Navigation',
        'difficulty': 'Medium',
        'base_passing_scr': 80,
      },
      {
        'scenario_id': 'zone_expressway',
        'name': 'Expressway Driving',
        'difficulty': 'Hard',
        'base_passing_scr': 80,
      },
      {
        'scenario_id': 'zone_multilane',
        'name': 'Multi-Lane Avenue Discipline',
        'difficulty': 'Medium',
        'base_passing_scr': 80,
      },
      {
        'scenario_id': 'zone_parking',
        'name': 'No Parking & Junction Clearance',
        'difficulty': 'Easy',
        'base_passing_scr': 80,
      },
      {
        'scenario_id': 'free_roam',
        'name': 'General City Driving',
        'difficulty': 'Normal',
        'base_passing_scr': 80,
      },
    ];

    for (final s in scenarios) {
      batch.insert('scenarios', s, conflictAlgorithm: ConflictAlgorithm.ignore);
    }

    // Seed LTO_RULES from ViolationCatalog
    for (final def in ViolationCatalog.byId.values) {
      batch.insert('lto_rules', {
        'rule_id': def.id,
        'code_name': 'LTO-${def.id.toUpperCase()}',
        'title': def.title,
        'description': def.description,
        'fine_amount': def.deduction * 100.0,
        'demerit_penalty': def.deduction,
        'violation_type': def.component,
      }, conflictAlgorithm: ConflictAlgorithm.ignore);
    }

    // Seed LTO_TRAFFIC_SIGNS
    const signs = [
      {
        'sign_id': 'sign_traffic_light',
        'sign_code': 'S1',
        'category': 'Traffic Signal',
        'name': 'Traffic Control Light',
        'asset_path': 'lib/coponents/traffic_light.dart',
        'associated_rule_id': 'beat_red_light',
      },
      {
        'sign_id': 'sign_stop',
        'sign_code': 'R1-1',
        'category': 'Regulatory / Priority',
        'name': 'Stop Sign',
        'asset_path': 'lib/coponents/stop_sign.dart',
        'associated_rule_id': 'disregarded_stop_sign',
      },
      {
        'sign_id': 'sign_speed_limit',
        'sign_code': 'R4-1',
        'category': 'Regulatory / Speed',
        'name': 'Speed Limit Sign',
        'asset_path': 'lib/coponents/speed_limit_sign.dart',
        'associated_rule_id': 'overspeeding',
      },
      {
        'sign_id': 'sign_one_way',
        'sign_code': 'R2-1',
        'category': 'Regulatory / Direction',
        'name': 'One-Way Sign',
        'asset_path': 'lib/coponents/one_way.dart',
        'associated_rule_id': 'wrong_way_sign',
      },
      {
        'sign_id': 'sign_no_u_turn',
        'sign_code': 'R3-13',
        'category': 'Prohibitory',
        'name': 'No U-Turn Sign',
        'asset_path': 'lib/coponents/no_u_turn.dart',
        'associated_rule_id': 'illegal_u_turn',
      },
      {
        'sign_id': 'sign_school_zone',
        'sign_code': 'W6-2',
        'category': 'Warning',
        'name': 'School Zone Sign',
        'asset_path': 'lib/coponents/school_zone.dart',
        'associated_rule_id': 'overspeeding',
      },
      {
        'sign_id': 'sign_pedestrian_crossing',
        'sign_code': 'W6-1',
        'category': 'Warning',
        'name': 'Pedestrian Crossing Sign',
        'asset_path': 'lib/coponents/pedestrian_crossing.dart',
        'associated_rule_id': 'failed_to_yield_crosswalk',
      },
    ];
    for (final sign in signs) {
      batch.insert(
        'lto_traffic_signs',
        sign,
        conflictAlgorithm: ConflictAlgorithm.ignore,
      );
    }
    await batch.commit(noResult: true);
  }

  /// Maps a violation rule_id to its corresponding sign_id (nullable for road markings)
  String? _mapRuleToSignId(String ruleId) {
    switch (ruleId) {
      case 'beat_red_light':
        return 'sign_traffic_light';
      case 'disregarded_stop_sign':
        return 'sign_stop';
      case 'overspeeding':
        return 'sign_speed_limit';
      case 'wrong_way_sign':
        return 'sign_one_way';
      case 'illegal_u_turn':
        return 'sign_no_u_turn';
      case 'failed_to_yield_crosswalk':
        return 'sign_pedestrian_crossing';
      default:
        return null;
    }
  }

  // =========================================================================
  // AUTH METHODS (Users)
  // =========================================================================
  Future<List> _readWebUsers() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_webKey);
    if (raw == null || raw.isEmpty) return [];
    final decoded = jsonDecode(raw);
    return decoded is List ? decoded : [];
  }

  Future emailExists(String email) async {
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

  Future registerUser(
    String username,
    String email,
    String password, {
    String licenseTarget = 'Non-Professional',
  }) async {
    final cleanUser = username.trim();
    final cleanEmail = email.trim();
    final nowIso = DateTime.now().toIso8601String();
    if (kIsWeb) {
      final users = await _readWebUsers();
      final id = users.length + 1;
      users.add({
        'user_id': id,
        'id': id,
        'username': cleanUser,
        'email': cleanEmail,
        'password_hash': password,
        'license_target': licenseTarget,
        'demerit_points': 0,
        'created_at': nowIso,
      });
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_webKey, jsonEncode(users));
      return id;
    }
    final db = await _database;
    return db.insert('users', {
      'username': cleanUser,
      'email': cleanEmail,
      'password_hash': password,
      'license_target': licenseTarget,
      'demerit_points': 0,
      'created_at': nowIso,
    });
  }

  Future<Map<String, dynamic>?> loginUser(String email, String password) async {
    final normalizedEmail = email.trim().toLowerCase();
    if (kIsWeb) {
      final users = await _readWebUsers();
      for (final u in users) {
        if (u is Map) {
          final storedEmail = (u['email'] ?? '')
              .toString()
              .trim()
              .toLowerCase();
          final storedPassword = (u['password_hash'] ?? u['password'] ?? '')
              .toString();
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
      where: 'LOWER(email) = ? AND password_hash = ?',
      whereArgs: [normalizedEmail, password],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return Map<String, dynamic>.from(rows.first);
  }

  Future<int?> _getUserIdByUsername(String username) async {
    final target = username.trim().toLowerCase();
    if (kIsWeb) {
      final users = await _readWebUsers();
      for (final u in users) {
        if (u is Map &&
            (u['username'] ?? '').toString().trim().toLowerCase() == target) {
          return (u['user_id'] ?? u['id']) as int?;
        }
      }
      return null;
    }
    final db = await _database;
    final rows = await db.query(
      'users',
      columns: ['user_id'],
      where: 'LOWER(username) = ?',
      whereArgs: [target],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return rows.first['user_id'] as int?;
  }
    /// Fetches full user profile details by [username]
  Future<Map<String, dynamic>?> getUserByUsername(String username) async {
    final target = username.trim().toLowerCase();

    if (kIsWeb) {
      final users = await _readWebUsers();
      for (final u in users) {
        if (u is Map &&
            (u['username'] ?? '').toString().trim().toLowerCase() == target) {
          return Map<String, dynamic>.from(u);
        }
      }
      return null;
    }

    final db = await _database;
    final rows = await db.query(
      'users',
      where: 'LOWER(username) = ?',
      whereArgs: [target],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return Map<String, dynamic>.from(rows.first);
  }

  /// Updates the user's LTO license target (e.g. Non-Professional, Professional)
  Future<void> updateLicenseTarget(String username, String newTarget) async {
    final target = username.trim().toLowerCase();

    if (kIsWeb) {
      final prefs = await SharedPreferences.getInstance();
      final users = await _readWebUsers();
      for (final u in users) {
        if (u is Map &&
            (u['username'] ?? '').toString().trim().toLowerCase() == target) {
          u['license_target'] = newTarget;
        }
      }
      await prefs.setString(_webKey, jsonEncode(users));
      return;
    }

    final db = await _database;
    await db.update(
      'users',
      {'license_target': newTarget},
      where: 'LOWER(username) = ?',
      whereArgs: [target],
    );
  }

  /// Verifies [oldPassword] and updates to [newPassword]. Returns true on success.
  Future<bool> changePassword({
    required String username,
    required String oldPassword,
    required String newPassword,
  }) async {
    final target = username.trim().toLowerCase();

    if (kIsWeb) {
      final prefs = await SharedPreferences.getInstance();
      final users = await _readWebUsers();
      for (final u in users) {
        if (u is Map &&
            (u['username'] ?? '').toString().trim().toLowerCase() == target) {
          final current =
              (u['password_hash'] ?? u['password'] ?? '').toString();
          if (current != oldPassword) return false;
          u['password_hash'] = newPassword;
          await prefs.setString(_webKey, jsonEncode(users));
          return true;
        }
      }
      return false;
    }

    final db = await _database;
    final rows = await db.query(
      'users',
      where: 'LOWER(username) = ? AND password_hash = ?',
      whereArgs: [target, oldPassword],
      limit: 1,
    );
    if (rows.isEmpty) return false;

    await db.update(
      'users',
      {'password_hash': newPassword},
      where: 'LOWER(username) = ?',
      whereArgs: [target],
    );
    return true;
  }


  // =========================================================================
  // EXAM PROGRESS, USER_PROGRESS & VIOLATION_LOGS METHODS
  // =========================================================================
  Future<List<Map<String, dynamic>>> _readWebScores() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_webScoresKey);
    if (raw == null || raw.isEmpty) return [];
    final decoded = jsonDecode(raw);
    if (decoded is List) {
      return decoded.map((e) => Map<String, dynamic>.from(e as Map)).toList();
    }
    return [];
  }

  Future<List<Map<String, dynamic>>> _readWebViolationLogs() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_webViolationLogsKey);
    if (raw == null || raw.isEmpty) return [];
    final decoded = jsonDecode(raw);
    if (decoded is List) {
      return decoded.map((e) => Map<String, dynamic>.from(e as Map)).toList();
    }
    return [];
  }

  /// Saves a completed exam attempt, logs deduplicated per-task violations into
  /// violation_logs, and updates user_progress + users.demerit_points.
  Future<int> saveExamResult({
    required String username,
    required int score,
    required bool passed,
    required List<String> violations,
    Map<String, List<ViolationRecord>> violationsByTask = const {},
    Map<String, int> scenarioScores = const {},
  }) async {

    final cleanUser = username.trim();
    final String violationsJson = jsonEncode(violations);
    final String nowIso = DateTime.now().toIso8601String();
    final int userId = (await _getUserIdByUsername(cleanUser)) ?? 0;
    if (kIsWeb) {
      final prefs = await SharedPreferences.getInstance();
      final allScores = await _readWebScores();
      final attemptId = allScores.length + 1;
      allScores.add({
        'id': attemptId,
        'username': cleanUser,
        'score': score,
        'passed': passed ? 1 : 0,
        'violations': violationsJson,
        'played_at': nowIso,
      });
      await prefs.setString(_webScoresKey, jsonEncode(allScores));
      // Save deduplicated per-task violations to violation_logs
      final logs = await _readWebViolationLogs();
      int nextLogId = logs.length + 1;
      int totalDemeritAdded = 0;
      for (final entry in violationsByTask.entries) {
        final String scenarioId = entry.key;
        for (final ViolationRecord v in entry.value) {
          totalDemeritAdded += v.deduction;
          logs.add({
            'log_id': nextLogId++,
            'user_id': userId,
            'attempt_id': attemptId,
            'scenario_id': scenarioId,
            'rule_id': v.violationId,
            'sign_id': _mapRuleToSignId(v.violationId),
            'timestamp': nowIso,
          });
        }
      }
      await prefs.setString(_webViolationLogsKey, jsonEncode(logs));
      // Update user demerit_points on web
      if (totalDemeritAdded > 0) {
        final users = await _readWebUsers();
        for (final u in users) {
          if (u is Map &&
              (u['username'] ?? '').toString().trim().toLowerCase() ==
                  cleanUser.toLowerCase()) {
            u['demerit_points'] =
                ((u['demerit_points'] ?? 0) as int) + totalDemeritAdded;
          }
        }
        await prefs.setString(_webKey, jsonEncode(users));
      }
      // Update user_progress high scores on web
      final rawProgress = prefs.getString(_webUserProgressKey);
      final List<Map<String, dynamic>> progressList =
          (rawProgress != null && rawProgress.isNotEmpty)
          ? (jsonDecode(rawProgress) as List)
                .map((e) => Map<String, dynamic>.from(e as Map))
                .toList()
          : [];
      for (final entry in scenarioScores.entries) {
        final existingIdx = progressList.indexWhere(
          (p) => p['user_id'] == userId && p['scenario_id'] == entry.key,
        );
        if (existingIdx >= 0) {
          final prevHigh =
              (progressList[existingIdx]['high_score'] ?? 0) as int;
          if (entry.value > prevHigh) {
            progressList[existingIdx]['high_score'] = entry.value;
          }
        } else {
          progressList.add({
            'progress_id': progressList.length + 1,
            'user_id': userId,
            'scenario_id': entry.key,
            'high_score': entry.value,
            'is_unlocked': 1,
          });
        }
      }
      await prefs.setString(_webUserProgressKey, jsonEncode(progressList));
      return attemptId;
    }
    final db = await _database;
    final int attemptId = await db.insert('exam_results', {
      'username': cleanUser,
      'score': score,
      'passed': passed ? 1 : 0,
      'violations': violationsJson,
      'played_at': nowIso,
    });
    int totalDemeritAdded = 0;
    // Insert deduplicated per-task violations into violation_logs
    for (final entry in violationsByTask.entries) {
      final String scenarioId = entry.key;
      for (final ViolationRecord v in entry.value) {
        totalDemeritAdded += v.deduction;
        await db.insert('violation_logs', {
          'user_id': userId,
          'attempt_id': attemptId,
          'scenario_id': scenarioId,
          'rule_id': v.violationId,
          'sign_id': _mapRuleToSignId(v.violationId),
          'timestamp': nowIso,
        });
      }
    }
    // Update user's cumulative demerit_points
    if (userId > 0 && totalDemeritAdded > 0) {
      await db.rawUpdate(
        'UPDATE users SET demerit_points = demerit_points + ? WHERE user_id = ?',
        [totalDemeritAdded, userId],
      );
    }
    // Upsert user_progress per scenario
    if (userId > 0) {
      for (final entry in scenarioScores.entries) {
        final existing = await db.query(
          'user_progress',
          where: 'user_id = ? AND scenario_id = ?',
          whereArgs: [userId, entry.key],
          limit: 1,
        );
        if (existing.isEmpty) {
          await db.insert('user_progress', {
            'user_id': userId,
            'scenario_id': entry.key,
            'high_score': entry.value,
            'is_unlocked': 1,
          });
        } else {
          final prevHigh = (existing.first['high_score'] ?? 0) as int;
          if (entry.value > prevHigh) {
            await db.update(
              'user_progress',
              {'high_score': entry.value},
              where: 'progress_id = ?',
              whereArgs: [existing.first['progress_id']],
            );
          }
        }
      }
    }
    return attemptId;
  }

  /// Fetches all saved exam attempts for [username], newest first
  Future<List<Map<String, dynamic>>> getExamResultsForUser(
    String username,
  ) async {
    final target = username.trim().toLowerCase();
    if (kIsWeb) {
      final allScores = await _readWebScores();
      final filtered = allScores
          .where(
            (row) =>
                (row['username'] ?? '').toString().trim().toLowerCase() ==
                target,
          )
          .toList();
      filtered.sort(
        (a, b) => (b['played_at'] ?? '').toString().compareTo(
          (a['played_at'] ?? '').toString(),
        ),
      );
      return filtered;
    }
    final db = await _database;
    final rows = await db.query(
      'exam_results',
      where: 'LOWER(username) = ?',
      whereArgs: [target],
      orderBy: 'played_at DESC',
    );
    return rows.map((r) => Map<String, dynamic>.from(r)).toList();
  }

  /// Fetches joined violation_logs + scenarios + lto_rules + lto_traffic_signs
  /// for a specific exam attempt (used by ProgressScreen).
  Future<List<Map<String, dynamic>>> getViolationLogsForAttempt(
    int attemptId,
  ) async {
    if (kIsWeb) {
      final logs = await _readWebViolationLogs();
      return logs.where((l) => l['attempt_id'] == attemptId).map((l) {
        final def = ViolationCatalog.byId[l['rule_id']];
        return {
          ...l,
          'rule_title': def?.title ?? l['rule_id'],
          'violation_type': def?.component ?? 'Traffic Rule',
          'demerit_penalty': def?.deduction ?? 10,
        };
      }).toList();
    }
    final db = await _database;
    final rows = await db.rawQuery(
      '''
SELECT
vl.log_id,
vl.user_id,
vl.attempt_id,
vl.scenario_id,
COALESCE(s.name, vl.scenario_id) AS scenario_name,
vl.rule_id,
COALESCE(r.title, vl.rule_id) AS rule_title,
COALESCE(r.violation_type, 'Traffic Rule') AS violation_type,
COALESCE(r.demerit_penalty, 10) AS demerit_penalty,
vl.sign_id,
ts.name AS sign_name,
vl.timestamp
FROM violation_logs vl
LEFT JOIN scenarios s ON vl.scenario_id = s.scenario_id
LEFT JOIN lto_rules r ON vl.rule_id = r.rule_id
LEFT JOIN lto_traffic_signs ts ON vl.sign_id = ts.sign_id
WHERE vl.attempt_id = ?
ORDER BY vl.log_id ASC
''',
      [attemptId],
    );
    return rows.map((r) => Map<String, dynamic>.from(r)).toList();
  }
}
